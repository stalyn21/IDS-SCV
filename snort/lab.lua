-- Changes of the lab to the snort.lua of Snort, which stays as it comes: snort --tweaks lab.
-- Snort loads this file at the end, so it changes the variables already built from HOME_NET.

local home = os.getenv('SNORT_HOME_NET') or error('SNORT_HOME_NET is not set: use snort-ids')

-- The protected host. The servers of the default rules (SSH_SERVERS...) are HOME_NET too.
for name in pairs(ips.variables.nets) do
    ips.variables.nets[name] = home
end
ips.variables.nets.EXTERNAL_NET = '!' .. home

ips.include = '/usr/local/etc/rules/local.rules'
-- The alerts of the inspectors, such as port_scan (gid 122).
ips.enable_builtin_rules = true

-- One line per alert on the console (the journal of the service)...
alert_fast = { file = false }

-- ...and one JSON object per alert, in the folder of -l.
alert_json =
{
    file = true,
    fields = 'timestamp action class msg gid sid rev proto src_addr src_port dst_addr dst_port',
}
