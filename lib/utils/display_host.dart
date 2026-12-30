/// [host] as it stands before a colon and a port: an IPv6 address in
/// brackets, since its own colons would run into the port's.
String displayHost(String host) =>
    host.contains(':') && !host.startsWith('[') ? '[$host]' : host;
