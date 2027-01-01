# Serves one message with 200 on every path, so the deploy stays up and shows what to fix.
# The text is read from a file on each request, so the launcher can change it while this runs.
use strict; use warnings; use IO::Socket::IP;
my ($port, $file) = @ARGV;
$SIG{CHLD} = 'IGNORE'; $SIG{PIPE} = 'IGNORE';
my $server = IO::Socket::IP->new(LocalHost => '::', LocalPort => $port, V6Only => 0, Listen => 64, ReuseAddr => 1, Type => SOCK_STREAM)
  // IO::Socket::IP->new(LocalHost => '0.0.0.0', LocalPort => $port, Listen => 64, ReuseAddr => 1, Type => SOCK_STREAM)
  // die "notice page: $@\n";
while (1) {
  my $client = $server->accept or next;
  my $pid = fork;
  if (defined $pid && $pid == 0) {
    close $server; alarm 10;
    while (my $line = <$client>) { last if $line =~ /^\r?\n$/ }
    my $text = ''; if (open my $in, '<', $file) { local $/; $text = <$in> // ''; }
    $text =~ s/&/&amp;/g; $text =~ s/</&lt;/g; $text =~ s/>/&gt;/g; $text =~ s/"/&quot;/g;
    my $body = qq{<!doctype html><meta charset="utf-8"><meta name="viewport" content="width=device-width">
<meta http-equiv="refresh" content="30"><title>Corteza setup</title>
<body style="font:16px/1.5 system-ui,sans-serif;max-width:40em;margin:4em auto;padding:0 1em">
<h1>Corteza isn't running yet</h1><p>$text</p>
<p>Your apps and records are untouched. This page reloads every 30 seconds.</p></body>\n};
    print $client "HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\nCache-Control: no-store\r\nContent-Length: "
      . length($body) . "\r\nConnection: close\r\n\r\n$body";
    close $client; exit 0;
  }
  close $client;
}
