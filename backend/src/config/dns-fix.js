// Local fix for networks whose DNS cannot resolve MongoDB's SRV records (querySrv ETIMEOUT / ECONNREFUSED).
// Set DNS_SERVERS=8.8.8.8,1.1.1.1 in .env. It only changes DNS inside this Node process. Not set on Vercel.
if (process.env.DNS_SERVERS) {
  require('dns').setServers(process.env.DNS_SERVERS.split(',').map((s) => s.trim()).filter(Boolean));
}
