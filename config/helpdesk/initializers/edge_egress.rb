# We are onboarding to edge service for all egress calls but we want to handle this
# at a single place instead of handling in app code at each place we make an 
# extenal call. So making below changes to introduce http_proxy environment variable
# which is honoured by all libraries making calls to use this proxy server. We are 
# also configuring no_proxy so that AWS related calls made by our application will 
# not go through edge egress as they want our provider calls to be within our network.
# Refer: https://www.linuxtutorials.org/set-http-proxy-linux-command-line/ and 
# https://about.gitlab.com/blog/2021/01/27/we-need-to-talk-no-proxy/
# Having the flag in redis so we can disable the redis key and restart if we want to 
# fallback to our own egress service in case of any issues in edge level.
if($redis_others.get("edge_egress_enabled").to_bool rescue false)
  EDGE_EGRESS_CONFIG = YAML.load_file(File.join(Rails.root, 'config', 'edge_egress.yml'))[Rails.env].symbolize_keys
  ENV['http_proxy'] = "http://#{EDGE_EGRESS_CONFIG[:proxy_user]}:X@#{EDGE_EGRESS_CONFIG[:proxy_addr]}:#{EDGE_EGRESS_CONFIG[:proxy_port]}"
  ENV['https_proxy'] = "http://#{EDGE_EGRESS_CONFIG[:proxy_user]}:X@#{EDGE_EGRESS_CONFIG[:proxy_addr]}:#{EDGE_EGRESS_CONFIG[:proxy_port]}"
  ENV['no_proxy'] = EDGE_EGRESS_CONFIG[:no_proxy].join(",")
end
