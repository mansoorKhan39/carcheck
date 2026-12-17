const test = require('node:test');
const assert = require('node:assert');
const dns = require('dns');

test('DNS_SERVERS in the environment changes the DNS servers Node uses; empty value changes nothing', () => {
  const original = dns.getServers();
  const path = require.resolve('../src/config/dns-fix');
  try {
    delete process.env.DNS_SERVERS;
    delete require.cache[path];
    require('../src/config/dns-fix');
    assert.deepStrictEqual(dns.getServers(), original);

    process.env.DNS_SERVERS = '8.8.8.8, 1.1.1.1';
    delete require.cache[path];
    require('../src/config/dns-fix');
    assert.deepStrictEqual(dns.getServers(), ['8.8.8.8', '1.1.1.1']);
  } finally {
    delete process.env.DNS_SERVERS;
    dns.setServers(original);
  }
});
