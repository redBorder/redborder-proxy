#!/usr/bin/env ruby

require 'digest'
require 'base64'
require 'yaml'
require 'net/ip'
require 'system/getifaddrs'
require 'netaddr'
require 'base64'

require File.join(ENV['RBLIB'] || '/usr/lib/redborder/lib', 'rb_manager_tls')

module Config_utils


    @modelist_path="/usr/lib/redborder/mode-list.yml"
    #Function to check if mode is valid (if defined in mode-list.yml)
    #Returns true if it's valid and false if not
    #TODO: protect from exception like file not found
    def self.check_mode(mode)
        mode_list = YAML.load_file(@modelist_path)
        return mode_list.map { |x| x["name"] }.include?(mode)
    end

    # Function that return an encript key from a provided string
    # compliance with serf encrypt_key (password of 16 bytes in base64 format)
    def self.get_encrypt_key(password)
        ret = nil
        unless password.nil?
            if password.class == String
                ret = Base64.encode64(Digest::MD5.hexdigest(password)[0..15]).chomp
            end
        end
        ret
    end

    # Function to check a valid IPv4 IP address
    # ipv4 parameter can be a hash with two keys:
    # - :ip -> ip to be checked
    # - :netmask -> mask to be checked
    # Or can be a string with CIDR or standard notation.
    def self.check_ipv4(ipv4)
        ret = true
        begin
            # convert ipv4 from string format "192.168.1.0/255.255.255.0" into hash {:ip => "192.168.1.0", :netmask => "255.255.255.0"}
            if ipv4.class == String
                unless ipv4.match(/^(?<ip>\d+\.\d+\.\d+\.\d+)\/(?<netmask>(?:\d+\.\d+\.\d+\.\d+)|\d+)$/).nil?
                    ipv4 = ipv4.match(/^(?<ip>\d+\.\d+\.\d+\.\d+)\/(?<netmask>(?:\d+\.\d+\.\d+\.\d+)|\d+)$/)
                else
                    ret = false
                end
            end
            x = NetAddr::CIDRv4.create("#{ipv4[:ip].nil? ? "0.0.0.0" : ipv4[:ip]}/#{ipv4[:netmask].nil? ? "255.255.255.255" : ipv4[:netmask]}")
        rescue NetAddr::ValidationError => e
            # error: netmask incorrect
            ret = false
        rescue => e
            # general error
            ret = false
        end
        ret
    end

   # Function to check a valid domain. Based on rfc1123 and sethostname().
   # Suggest rfc1178
   # Max of 253 characters with hostname
   def self.check_domain(domain)
     ret = false
     unless (domain =~ /^(([a-zA-Z0-9]|[a-zA-Z0-9][a-zA-Z0-9\-]*[a-zA-Z0-9])\.)*([A-Za-z0-9]|[A-Za-z0-9][A-Za-z0-9\-]*[A-Za-z0-9])$/).nil?
       ret = true
     end
     ret
   end

  # Function to check a valid cloud address
   # Suggest rfc1178
   # Max of 253 characters with hostname
   def self.check_cloud_address(cloud_address)
    ret = false
    unless (cloud_address =~ /^(([a-zA-Z0-9]|[a-zA-Z0-9][a-zA-Z0-9\-]*[a-zA-Z0-9])\.)*([A-Za-z0-9]|[A-Za-z0-9][A-Za-z0-9\-]*[A-Za-z0-9])$/).nil?
      ret = true
    end
    ret
  end

   # Function to check hostname. # Based on rfc1123 and sethostname()
   # Max of 63 characters
   def self.check_hostname(name)
     ret = false
     unless (name =~ /^([A-Za-z0-9]|[A-Za-z0-9][A-Za-z0-9\-]*[A-Za-z0-9])$/).nil?
       ret = true
     end
     ret
   end

    #TODO: Function to check encrypt key format
    def self.check_encryptkey(encrypt_key)
      return true
    end

    # Function that return true if the interface dev has a default route or false if not
    def self.has_default_route?(dev)
      ret = false
      Net::IP.routes.each do |r|
        if r.to_h[:dev] == dev.to_s
          if r.to_h[:prefix] == "default"
            ret = true
            break
          end
        end
      end
      ret
    end

    # Function that retrun the gateway if exist for dev interface
    def self.get_gateway(dev)
      ret = nil
      Net::IP.routes.each do |r|
        route = r.to_h
        next unless route[:dev] == dev
        next unless route[:prefix] == "default"
        ret = route[:via]
      end
      ret
    end

    # Function that return the first route non default for one dev interface
    def self.get_first_route(dev)
      ret = {}
      Net::IP.routes.each do |r|
        route = r.to_h
        next unless route[:dev] == dev
        next unless route[:prefix] != "default"
        ret = route
        break
      end
      ret
    end

    # TODO ipv6 support
    def self.get_ipv4_network(devname)
      hsh = {}
      # looking for device with default route
      Net::IP.routes.each do |r|
          unless r.to_h[:via].nil?
              if r.to_h[:dev] == devname
                  if r.to_h[:prefix] == "default" or r.to_h[:prefix] == "0.0.0.0/0"
                      hsh[:gateway] = r.to_h[:via]
                      break
                  end
              end
          end
      end
      System.get_all_ifaddrs.each do |i|
          if i[:interface].to_s == devname
              if i[:inet_addr].ipv4?
                  hsh[:ip] = i[:inet_addr].to_s
                  hsh[:netmask] = i[:netmask].to_s
              end
          end
      end
      hsh
    end

    # Function that return a hash with route object that contains the default route
    # with maximun metric
    def self.get_default_max_metric
      ret = {}
      Net::IP.routes.each do |r|
        route = r.to_h
        route[:metric] = 1 if route[:metric].nil?
        # only perform with default routes
        if route[:prefix] == "default"
          if ret.empty?
            # first default route founded
            ret = route
          else
            # new route has metric bigger than saved route?
            if route[:metric] > ret[:metric]
              ret = route # this is the new saved route
            end
          end
        end
      end
      ret
    end

   # POSTGRESQL PARAMETER CHECKS
   #TODO
   def self.check_sql_host(host)
       return true
   end
   #TODO
   def self.check_sql_port(port)
       return true
   end
   #TODO
   def self.check_sql_superuser(superuser)
       return true
   end
   #TODO
   def self.check_sql_password(password)
       return true
   end

   #S3 PARAMETER CHECKS
   #TODO
   def self.check_accesskey(access_key)
       return true
   end
   #TODO
   def self.check_secretkey(secret_key)
       return true
   end
   #TODO
   def self.check_s3bucket(bucket)
       return true
   end
   #TODO
   def self.check_s3endpoint(endpoint)
       return true
   end

   #ELASTICACHE PARAMETER CHECKS
   #TODO
   def self.check_elasticache_cfg_address(address)
       return true
   end
   #TODO
   def self.check_elasticache_cfg_port(port)
       return true
   end


  #####################################
  # Network configuration (ifcfg/DNS) #
  #####################################
  # Shared by rb_init_conf (first setup) and rb_change_network (once the
  # sensor is associated). Segments (bridges) are not handled here.

  NETWORK_SCRIPTS_DIR = '/etc/sysconfig/network-scripts'
  SYSCONFIG_NETWORK   = '/etc/sysconfig/network'
  NETWORK_BACKUP_DIR  = '/var/lib/redborder/network_backups'

  # Write DNS servers into /etc/sysconfig/network (DNS1..DNSn).
  # Raises ArgumentError if any address is not a valid IPv4.
  def self.write_dns_config(dns)
    dns = Array(dns)
    dns.each do |dns_ip|
      raise ArgumentError, "Invalid DNS Address #{dns_ip}" unless check_ipv4({:ip => dns_ip})
    end
    File.open(SYSCONFIG_NETWORK, 'w') do |f|
      dns.each_with_index { |dns_ip, i| f.puts "DNS#{i+1}=#{dns_ip}" }
    end
  end

  # Write /etc/sysconfig/network-scripts/ifcfg-<dev> for every interface.
  # interfaces: [{"device"=>, "mode"=>"dhcp"|"static", "ip"=>, "netmask"=>, "gateway"=>}]
  # Only the management interface gets the default route, so ohai reports
  # its IP as node['ipaddress'] (used by the manager to update the sensor IP).
  # Raises ArgumentError on an invalid static configuration.
  def self.write_interfaces_config(interfaces, management_interface)
    Array(interfaces).each do |iface|
      dev = iface['device']
      iface_mode = iface['mode']

      if iface_mode != 'dhcp' && dev != management_interface &&
         !check_ipv4(ip: iface['ip'], netmask: iface['netmask'], gateway: iface['gateway'])
        raise ArgumentError, "Invalid network configuration for device #{dev}"
      end

      File.open("#{NETWORK_SCRIPTS_DIR}/ifcfg-#{dev}", 'w') do |f|
        # Commom configuration to all interfaces
        f.puts "BOOTPROTO=#{iface_mode}"
        f.puts "DEVICE=#{dev}"
        f.puts "ONBOOT=yes"
        dev_uuid = File.read("/proc/sys/kernel/random/uuid").chomp
        f.puts "UUID=#{dev_uuid}"

        if iface_mode != 'dhcp'
          f.puts "IPADDR=#{iface['ip']}" if iface['ip']
          f.puts "NETMASK=#{iface['netmask']}" if iface['netmask']
          f.puts "GATEWAY=#{iface['gateway']}" if iface['gateway'] && !iface['gateway'].to_s.empty?
          f.puts(dev == management_interface || management_interface.nil? ? "DEFROUTE=yes" : "DEFROUTE=no")
        else
          # Specific settings for DHCP
          f.puts "PEERDNS=no"
          f.puts "DEFROUTE=no" unless dev == management_interface
        end
      end
    end
  end

  def self.restart_network
    system('pkill dhclient &> /dev/null')
    system('service network restart &> /dev/null')
    sleep 10
  end

  # Copy every ifcfg-* file plus /etc/sysconfig/network to a timestamped
  # directory. Returns the backup directory.
  def self.backup_network_config
    dir = File.join(NETWORK_BACKUP_DIR, Time.now.strftime('%Y%m%d%H%M%S'))
    FileUtils.mkdir_p(File.join(dir, 'network-scripts'))
    Dir.glob("#{NETWORK_SCRIPTS_DIR}/ifcfg-*").each do |f|
      FileUtils.cp(f, File.join(dir, 'network-scripts'), preserve: true)
    end
    FileUtils.cp(SYSCONFIG_NETWORK, dir, preserve: true) if File.exist?(SYSCONFIG_NETWORK)
    dir
  end

  # Restore a backup made by backup_network_config and restart the network.
  def self.restore_network_config(dir)
    Dir.glob("#{NETWORK_SCRIPTS_DIR}/ifcfg-*").each do |f|
      next if File.basename(f) == 'ifcfg-lo'
      File.delete(f)
    end
    Dir.glob(File.join(dir, 'network-scripts', 'ifcfg-*')).each do |f|
      FileUtils.cp(f, NETWORK_SCRIPTS_DIR, preserve: true)
    end
    backup_network = File.join(dir, 'network')
    if File.exist?(backup_network)
      FileUtils.cp(backup_network, SYSCONFIG_NETWORK, preserve: true)
    else
      File.delete(SYSCONFIG_NETWORK) if File.exist?(SYSCONFIG_NETWORK)
    end
    restart_network
  end

  # Chef server [host, port] taken from /etc/chef/client.rb, or nil.
  def self.chef_server_endpoint
    content = File.read('/etc/chef/client.rb')
    url = content[/^\s*chef_server_url\s+['"]([^'"]+)['"]/, 1]
    return nil unless url
    uri = URI.parse(url)
    [uri.host, uri.port || 443]
  rescue StandardError
    nil
  end

  # Check that the chef server (the manager) is reachable through TCP. This is
  # what the sensor needs to keep reporting its IP to the manager.
  def self.manager_reachable?(timeout = 5)
    host, port = chef_server_endpoint
    return false unless host
    Socket.tcp(host, port, connect_timeout: timeout) { true }
  rescue StandardError
    false
  end

  # Duplicate address detection with arping (same check ifup-eth does before
  # bringing up a static IP, which makes it fail). Returns the MAC of the host
  # already using ip, or nil if it is free or it cannot be checked (i.e. the
  # device is down).
  def self.ip_in_use_by(ip, dev)
    out = `arping -D -c 2 -w 3 -I #{dev} #{ip} 2>/dev/null`
    return nil unless $?.exitstatus == 1
    out[/reply from #{Regexp.escape(ip)} \[([0-9A-Fa-f:]+)\]/, 1] || 'unknown MAC'
  end

  def self.is_local_tty
    system('tty | egrep -q "/dev/tty[S0-9][0-9]*"')
    $?.success?
  end

  # Resolve packages.redborder.com, retrying to give the network time to
  # come up (e.g. right after a restart or while DHCP is negotiating).
  # /etc/hosts is checked before DNS, like the system resolver does.
  def self.has_internet?(host = 'packages.redborder.com', retries: 5, wait: 5)
    require 'resolv'
    attempts = 0
    begin
      attempts += 1
      Resolv::DNS.open do |dns|
        dns.timeouts = 5
        Resolv.new([Resolv::Hosts.new, dns]).getaddress(host)
      end
      true
    rescue Resolv::ResolvError
      if attempts < retries
        puts "Could not resolve #{host} (attempt #{attempts}/#{retries}), retrying in #{wait}s..."
        sleep wait
        retry
      end
      false
    end
  end

  # True once the sensor has been associated (it has a chef client key).
  def self.sensor_associated?
    File.exist?('/etc/chef/client.pem')
  end

end

## vim:ts=4:sw=4:expandtab:ai:nowrap:formatoptions=croqln:
