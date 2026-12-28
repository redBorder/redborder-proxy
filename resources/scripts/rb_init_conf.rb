#!/usr/bin/env ruby

# Run initial server configuration from /etc/redborder/rb_init_conf.yml
# 1. Set hostname + cdomain
# 2. Configure network (on-premise only)
# 3. Configure dns (on-premise only)
# 4. Create serf configuration files
#
# note: Don't calculate encrypt_key

require 'yaml'
require 'ipaddr'
require 'netaddr'
require 'system/getifaddrs'
require 'json'
require File.join(ENV['RBLIB'].nil? ? '/usr/lib/redborder/lib' : ENV['RBLIB'],'rb_config_utils.rb')

RBETC = ENV['RBETC'].nil? ? '/etc/redborder' : ENV['RBETC']
INITCONF="#{RBETC}/rb_init_conf.yml"

init_conf = YAML.load_file(INITCONF)

cloud_address = init_conf['cloud_address']
cdomain = init_conf['cdomain']
manager_fingerprint = init_conf['manager_fingerprint']

network = init_conf['network']

management_interface = init_conf['network']['management_interface'] if init_conf['network'] && init_conf['network']['management_interface']

# Create file with bash env variables
open("/etc/redborder/rb_init_conf.conf", "w") { |f|
  f.puts "#REDBORDER ENV VARIABLES"
}

# Set cdomain file
File.open("/etc/redborder/cdomain", "w") { |f| f.puts "#{cdomain}" }

unless network.nil? # network will not be defined in cloud deployments

  # Disable and stop NetworkManager
  system('systemctl disable NetworkManager &> /dev/null')
  system('systemctl stop NetworkManager &> /dev/null')

  # Enable network service
  system('systemctl enable network &> /dev/null')
  system('systemctl start network &> /dev/null')

  # Configure DNS
  unless network['dns'].nil?
    begin
      Config_utils.write_dns_config(network['dns'])
    rescue ArgumentError
      p err_msg = "Invalid DNS Address. Please review #{INITCONF} file"
      exit 1
    end
  end

  # Configure NETWORK
  begin
    Config_utils.write_interfaces_config(network['interfaces'], management_interface)
  rescue ArgumentError => e
    p err_msg = "#{e.message}. Please review #{INITCONF} file"
    exit 1
  end

  # Restart network
  Config_utils.restart_network
end

# Check network connectivity. Try to resolve packages.redborder.com
unless Config_utils.has_internet?
  puts '[!] Error: Trying to resolv packages.redborder.com failed. Please check your network settings or contact your system administrator.'
  exit 1
end

##############################
# Accept chef-client license #
##############################
system('chef-client &>/dev/null')

####################
# Set UTC timezone #
####################

system("timedatectl set-timezone UTC")
# TODO
#system("ntpdate pool.ntp.org")

# Upgrade system
system('yum install systemd -y')

###########################
# configure cloud address #
###########################
if Config_utils.check_cloud_address(cloud_address)
  begin
    RbManagerTls.check!(cloud_address, manager_fingerprint)
  rescue RbManagerTls::Error => e
    puts "Error: the sensor has not been registered. #{e.message}"
    exit 1
  end
  PROXYOPTS="-i -d -f"
  system("/usr/lib/redborder/bin/rb_register_url.sh -u #{cloud_address} -c #{cdomain} #{PROXYOPTS} #{manager_fingerprint.to_s.empty? ? "-w" : "-F #{RbManagerTls.normalize(manager_fingerprint)}"}")
else
  p err_msg = "Invalid cloud address. Please review #{INITCONF} file"
  exit 1
end
