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
%w[shadowrocket/rule.conf shadowrocket/local_rule.conf stash/rule.ini].each do |file|
  rules = lines(file)
  order = %w[LocalAreaNetwork.list BanEasyListChina.list Direct.list Apple-AI.list AI.list Amazon.list YouTube.list Netflix.list Nintendo.list Steam.list AppleTV.list Apple.list ProxyGFWlist.list ChinaDomain.list]
  indices = order.map { |name| rules.index { |r| r.include?("/" + name) } || abort("Missing #{name} in #{file}") }
  check(indices == indices.sort && [0,2].all? { |i| rules[indices[i]].include?("DIRECT") }, file)
end
check(lines("shadowrocket/local_rule.conf").grep(/^FINAL,/) == ["FINAL,DIRECT"], "Fallback")
Dir["{stash,shadowrocket,box_for_magisk,ruleset}/*"].each do |file|
  check(!File.basename(file).match?(/pokemon/i), file)
  check(!File.read(file).match?(/pokemon|niantic|pokedex|ptcgp|app-41283|cdn-dena|DOMAIN-KEYWORD,(?:googleapis|g-tun)/i), file)
  File.read(file).scan(%r{orange23qi/Clash/(?:refs/heads/)?main/(ruleset/[\w.-]+)}) { |path| check(File.file?(path.first), path.first) }
end
puts "Routing checks passed"
