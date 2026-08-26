module Asset
	module SanitizerHelper

		def escape_quotes(string)
			escape_hash = {
				"'" => '&apos;',
				'&' => '&amp;',
				'"' => '&quot;',
				'<' => '&lt;',
				'>' => '&gt;',
				'\\' => '\\\\'
			}
			string.gsub(/['&\\"<>]/, escape_hash)
		end
		
	end
end
