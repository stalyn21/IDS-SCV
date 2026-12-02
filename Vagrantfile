# Two machines on a private network: "ids" runs Snort 3 and "attacker" attacks it.
#   vagrant up                 both machines (the first one compiles Snort: about 15 minutes)
#   vagrant ssh attacker -c "sudo /vagrant/attacks/run.sh 192.168.56.10"
#   vagrant ssh ids -c "sudo tail -f /var/log/snort/alert_json.txt"
# Works with VirtualBox and with libvirt (vagrant-libvirt plugin).

IDS = "192.168.56.10"
ATTACKER = "192.168.56.20"

Vagrant.configure("2") do |config|
  config.vm.box = "bento/ubuntu-26.04"
  config.vm.box_version = "202606.01.0"

  # rsync works the same with both providers, without guest additions or NFS.
  config.vm.synced_folder ".", "/vagrant", type: "rsync", rsync__exclude: [".git/"]

  config.vm.provider "virtualbox" do |vb|
    vb.memory = 1024
    vb.cpus = 1
  end
  config.vm.provider "libvirt" do |lv|
    lv.memory = 1024
    lv.cpus = 1
  end

  config.vm.define "ids", primary: true do |ids|
    ids.vm.hostname = "ids"
    ids.vm.network "private_network", ip: IDS
    # Compiling Snort needs more memory and CPUs than running it.
    ids.vm.provider("virtualbox") { |vb| vb.memory = 3072; vb.cpus = 2 }
    ids.vm.provider("libvirt") { |lv| lv.memory = 3072; lv.cpus = 2 }
    ids.vm.provision "shell", inline: "bash /vagrant/provision/snort.sh #{IDS}"
  end

  config.vm.define "attacker" do |attacker|
    attacker.vm.hostname = "attacker"
    attacker.vm.network "private_network", ip: ATTACKER
    attacker.vm.provision "shell", inline: "bash /vagrant/provision/attacker.sh"
  end
end
