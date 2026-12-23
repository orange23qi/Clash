require "yaml"
Dir.chdir(File.expand_path("..", __dir__))
def check(ok, message)
  abort message unless ok
end
def lines(path)
  File.readlines(path, chomp: true).map(&:strip).reject { |s| s.empty? || s.start_with?("#", ";") }
end

direct = lines("ruleset/Direct.list")
check(direct.uniq == direct && direct.all? { |r| r.match?(/\ADOMAIN(?:-SUFFIX)?,[a-z0-9.-]+\z/) }, "Invalid direct list")
def matches(rules, host)
  rules.any? do |rule|
    type, domain = rule.split(",")
    host == domain || (type == "DOMAIN-SUFFIX" && host.end_with?("." + domain))
  end
end
%w[cdn-ali.content.steamchina.com s3.cn-north-1.amazonaws.com.cn upos-hz-mirrorakam.akamaized.net www.microsoft.com].each do |host|
  check(matches(direct, host), "Missing direct host #{host}")
end
%w[apple-relay.apple.com apps.mzstatic.com guzzoni.apple.com tv.apple.com netflix.com youtube.com
   accounts.nintendo.com login.steampowered.com id.sonyentertainmentnetwork.com
   media.akamaized.net example.cloudfront.net auth.microsoft.com copilot.microsoft.com].each do |host|
  check(!matches(direct, host), "Direct override for #{host}")
end
check(matches(lines("ruleset/Nintendo.list"), "accounts.nintendo.com"), "Missing Nintendo login")
%w[stash/config.yaml box_for_magisk/config.yaml].each do |file|
  doc = YAML.load_file(file)
  rules = doc.fetch("rules")
  targets = doc.fetch("proxy-groups").map { |g| g.fetch("name") } + %w[DIRECT REJECT]
  rules.each do |rule|
    fields = rule.split(",")
    fields.pop if fields.last == "no-resolve"
    check(targets.include?(fields.last), "Unknown policy in #{file}: #{rule}")
  end
  rules.grep(/^RULE-SET,/).each { |r| doc.fetch("rule-providers").fetch(r.split(",")[1]) }
  check(rules.include?("RULE-SET,LocalAreaNetwork,DIRECT"), file)
  if file.start_with?("box")
    i = rules.index("RULE-SET,BanProgramAD,BanProgramAD")
    check(rules[i+1, direct.length] == direct.map { |r| r + ",DIRECT" }, "Android direct list drift")
  else
    check(rules.index("RULE-SET,BanEasyListChina,🛑 Advertising") < rules.index("RULE-SET,Direct,DIRECT") &&
          rules.index("RULE-SET,Direct,DIRECT") < rules.index("RULE-SET,AppleIntelligence,💬 Intelligence"), file)
  end
end
%w[shadowrocket/rule.conf stash/rule.ini].each do |file|
  rules = lines(file)
  order = %w[LocalAreaNetwork.list BanEasyListChina.list Direct.list Apple-AI.list AI.list Amazon.list YouTube.list Netflix.list Nintendo.list Steam.list AppleTV.list Apple.list AWSDirect.list ProxyGFWlist.list ChinaDomain.list]
  indices = order.map { |name| rules.index { |r| r.include?("/" + name) } || abort("Missing #{name} in #{file}") }
  check(indices == indices.sort && [0,2,order.index("AWSDirect.list")].all? { |i| rules[indices[i]].include?("DIRECT") }, file)
end
profile = lines("shadowrocket/rule.conf")
check(profile.grep(/^FINAL,/) == ["FINAL,🐟 Final"], "Fallback")
check(profile.grep(/^🐟 Final = select,DIRECT,.*policy-select-name=DIRECT$/).one?, "Default must be DIRECT")
Dir["{stash,shadowrocket,box_for_magisk,ruleset}/*"].each do |file|
  check(!File.basename(file).match?(/pokemon/i), file)
  check(!File.read(file).match?(/pokemon|niantic|pokedex|ptcgp|app-41283|cdn-dena|DOMAIN-KEYWORD,(?:googleapis|g-tun)/i), file)
  File.read(file).scan(%r{orange23qi/Clash/(?:refs/heads/)?main/(ruleset/[\w.-]+)}) { |path| check(File.file?(path.first), path.first) }
end
require "ipaddr"
amazon = lines("ruleset/Amazon.list")
aws = lines("ruleset/AWSDirect.list")
check(amazon.none? { |r| r.start_with?("PROCESS-NAME,") }, "Process rule in shared iOS list")
check(amazon.none? { |x| x.start_with?("IP-") }, "Amazon IP hijack")
check(aws.uniq == aws && aws.grep(/^IP-/).all? { |x| x.end_with?(",no-resolve") }, "AWS CIDR flags")
networks = aws.grep(/^IP-CIDR,/).map { |r| IPAddr.new(r.split(",")[1]) }
check(networks.any? { |n| n.include?("54.156.1.2") }, "Missing AWS peer network")
check(networks.none? { |n| n.include?("18.194.1.2") }, "WhatsApp exception")
def amazon_match(rules, host)
  matches(rules.grep(/^DOMAIN(?:-SUFFIX)?,/), host) ||
    rules.grep(/^DOMAIN-KEYWORD,/).any? { |r| host.include?(r.split(",")[1]) }
end
%w[example.cloudfront.net assets.s3.amazonaws.com ec2.us-west-2.amazonaws.com
   example.elasticbeanstalk.com site.amplifyapp.com].each do |host|
  check(!amazon_match(amazon, host) && matches(aws, host), "AWS override #{host}")
end
%w[www.amazon.co.jp www.primevideo.com atv-ps.amazon.com video.aiv-cdn.net
   d1v5ir2lpwr8os.cloudfront.net cognito-idp.us-west-2.amazonaws.com
   gamelift.ap-northeast-1.amazonaws.com disney.execute-api.us-east-1.amazonaws.com].each do |host|
  check(amazon_match(amazon, host), "Missing Amazon service #{host}")
end
version = File.read("shadowrocket/version.txt").strip
check(version.match?(/\A\d{4}\.\d{2}\.\d{2}\.\d+\z/), "Bad release number")
check(File.open("shadowrocket/rule.conf", &:readline).start_with?("# Version: #{version} |"), "Version header")
marker = "📌 配置版本 #{version} = select,DIRECT,hidden=0"
check(profile[profile.index("[Proxy Group]")+1] == marker, "First visible group must show version")
check(profile.grep(/配置版本/) == [marker], "Version group must be unique and unused")
%w[shadowrocket/rule.conf stash/config.yaml stash/rule.ini].each do |file|
  %w[Amazon AWSDirect].each do |name|
    check(File.read(file).include?("orange23qi/Clash/refs/heads/main/ruleset/#{name}.list"), file)
  end
end
stash = YAML.load_file("stash/config.yaml").fetch("rules")
i = stash.index("RULE-SET,AWSDirect,DIRECT")
check(stash[i-1] == "RULE-SET,Apple,🍎 Apple" && stash[i+1].start_with?("RULE-SET,ProxyGFWlist,"), "Stash AWS order")
box = YAML.load_file("box_for_magisk/config.yaml").fetch("rules")
i = box.index("RULE-SET,ProxyGFWlist,Global")
inline = aws.map { |r| r.sub(/(,no-resolve)?\z/) { ",DIRECT" + $1.to_s } }
check(box[i-inline.size, inline.size] == inline && box.index("RULE-SET,ProxyMedia,GlobalMedia") < i-inline.size, "Android AWS order")
puts "Routing checks passed"
