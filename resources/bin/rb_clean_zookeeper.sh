source /usr/lib/redborder/lib/rb_functions.sh

force=0
consumersdata=0
startservices=1
kafkaclean=0
# Stopped while the data is cleaned, in this order: chef-client first (it starts services), then
# the services that use kafka, then kafka and zookeeper (their data cannot be deleted while they run)
ds_services_stop="chef-client redborder-netflow2kafka redborder-sflow2kafka n2klocd redborder-monitor redborder-syslog2kafka redborder-nmsp k2http redborder-vortex redborder-ale redborder-scanner"
zk_services_stop="kafka zookeeper"
zk_services_start="zookeeper kafka"
# The services that were running: the only ones started again
active_services=""

function usage() {
  echo "rb_clean_zookeeper.sh [-h][-f][-c][-l][-k]"
  echo " -h -> print this help"
  echo " -l -> do not start services at the end"
  echo " -k -> clean kafka information too"
  echo " -f -> do not ask"
  exit 0
}

function clean_consumers() {
  local path="/consumers"
  response=$(/usr/bin/zkCli.sh -server localhost:2181 ls /consumers 2>/dev/null | grep '^\[.*\]$')

  # Remove brackets, split by comma, and trim whitespace
  IFS=',' read -ra children <<< "${response#[}"
  for child in "${children[@]}"; do
    child="${child%]}"
    child="$(echo "$child" | xargs)"  # Trim whitespace
    [[ -n "$child" ]] && echo "Deleting: $path/$child"
    /usr/bin/zkCli.sh -server localhost:2181 delete $path/$child 2>/dev/null | grep '^\[.*\]$'
  done
}

# Stops the services that are running, in order, and keeps them in active_services
function stop_services() {
  local service_name
  for service_name in "$@"; do
    if systemctl is-active --quiet "$service_name"; then
      active_services="$active_services $service_name"
      systemctl stop "$service_name"
    fi
  done
}

function wait_active() {
  local service_name=$1
  local i
  for i in $(seq 1 30); do
    systemctl is-active --quiet "$service_name" && return 0
    sleep 1
  done
  echo "Warning: $service_name is not running"
  return 1
}

# Starts again the services that were running and are stopped (zookeeper and kafka first)
function start_services() {
  local service_name
  for service_name in $zk_services_start $active_services; do
    [[ " $active_services " == *" $service_name "* ]] || continue
    systemctl is-active --quiet "$service_name" && continue
    if systemctl start "$service_name"; then
      echo "Service '$service_name' started successfully."
    else
      echo "Failed to start '$service_name'. Please check the service logs."
    fi
  done
}

while getopts "fydschlk" name

do
  case $name in
    f) force=1;;
    c) consumersdata=1;;
    l) startservices=0;;
    k) kafkaclean=1;;
    h) usage;;
  esac
done

if [ $force -eq 0 ]; then
  echo -n "Are you sure you want to clean zookeeper data (y/N)? "
  read VAR
else
  VAR="y"
fi

if [ "x$VAR" == "xy" -o "x$VAR" == "xY" ]; then
  stop_services $ds_services_stop

  if [ $consumersdata -eq 0 ]; then
    stop_services $zk_services_stop

    e_title "Deleting all zookeeper data"
    rm -rf /var/lib/zookeeper/version-2/* /tmp/zookeeper/version-2/*

    if [ $kafkaclean -eq 1 ]; then
      e_title "Deleting all kafka data"
      rm -rf /var/lib/kafka/* /tmp/kafka/*
    fi

    if [ $startservices -eq 1 ]; then
      systemctl start zookeeper
      wait_active zookeeper
      sleep 5
      systemctl start kafka
      wait_active kafka
      sleep 5
      /usr/lib/redborder/bin/rb_create_topics | grep -v 'Due to limitations in metric names'
    fi
  else
    systemctl start zookeeper
    wait_active zookeeper
    e_title "Deleting specific zookeeper data"
    clean_consumers
  fi

  if [ $startservices -eq 1 ]; then
    start_services
  fi
fi
