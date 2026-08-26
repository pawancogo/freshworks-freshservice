class Sanitize
	module CustomConfig
	HTML_RELAXED = {
      :elements => %w[
        a abbr acronym address audio b bdo blockquote br caption cite code col colgroup dd del details dfn dl div
        dt em font figcaption figure h1 h2 h3 h4 h5 h6 hgroup hr i img ins kbd li mark
        ol p pre q rp rt ruby s samp section summary small strike strong sub sup table tbody td
        tfoot th thead time tr tt u ul var wbr span source video
      ],
      remove_contents: %w[style title script math svg],
      :attributes => {
        :all         => ['dir', 'lang', 'title','style', 'id', 'align', 'class', 'rel'],
        # We've added support for specific data attributes to anchor tag to open side modals and perform JS actions in ember FE.
        # To do this we need identify the type of activity content and also have the id of the content which we need to make an API call.
        # Example: To open email communication side modal when email activities link is clicked, ember FE will identify that this is an email communication activity
        # and make API call to email communications API with the ID present in the data-activity-transition-id attribute to get the email content and open the respective side modal.
        # Sample anchor tag with these data attributes: <a data-activity-transition-type="email_communications" data-activity-transition-id="16" rel="noreferrer">Sample</a>
        # data-freddy-generated div is used to track the replies/notes created using the Freddy generated response.
        # contenteditable, data-at-mentioned-user-id, data-at-mentioned-user-email are used for @mention capability in ticket conversations
        'a'          => %w[href target data-activity-transition-type data-activity-transition-id contenteditable data-at-mentioned-user-id data-at-mentioned-user-email],
        'blockquote' => ['cite',"class"],
        'col'        => ['span', 'width'],
        'colgroup'   => ['span', 'width'],
        'del'        => ['cite', 'datetime'],
        'img'        => ['align', 'alt', 'height', 'src', 'width', 'class', 'data-id', 'data-height','rel','data-store-type'],
        'ins'        => ['cite', 'datetime'],
        'ol'         => ['start', 'reversed', 'type'],
        'q'          => ['cite'],
        'table'      => ['summary', 'width', 'border', 'cellspacing', 'cellpadding'],
        'td'         => ['abbr', 'axis', 'colspan', 'rowspan', 'width'],
        'th'         => ['abbr', 'axis', 'colspan', 'rowspan', 'scope', 'width'],
        'time'       => ['datetime', 'pubdate'],
        'ul'         => ['type'],
        'div'        => %w(class data-freddy-generated),
        'source'     => ['src', 'type'],
        'audio'      => ['controls', 'width', 'height'],
        'video'      => ['src', 'width', 'height', 'crossorigin', 'poster', 'preload', 'autoplay', 'mediagroup', 'loop', 'muted', 'controls'],
        'pre'        => ['rel','code-brush'],
        'font'       => ['color']
      },
      :add_attributes => {
        'a' => {'rel' => 'noreferrer'}
      },
      :protocols => {
        'a'          => {'href' => ['ftp', 'http', 'https', 'mailto', 'sip', 'tel', 'callto', 'labtech', :relative], 'target' => ['_blank', '_self', '_parent', '_top', :relative]},
        'blockquote' => {'cite' => ['http', 'https', :relative]},
        'del'        => {'cite' => ['http', 'https', :relative]},
        'img'        => {'src'  => ['http', 'https', :relative]},
        'ins'        => {'cite' => ['http', 'https', :relative]},
        'q'          => {'cite' => ['http', 'https', :relative]},
        'source'     => {'src'	=> ['http', 'https', :relative]}
      }
    }


     def self.unlink_object_data_attribute?(node)
      (node.name.eql? 'object') && !!(node.attributes['data'].try(:value) =~ /base[0-9]|javascript:/i)
    end

    ARTICLE_WHITELIST = {
      :elements => HTML_RELAXED[:elements] + ['iframe', 'object', 'param', 'embed', 'canvas', 'video', 'track'],
      :attributes => {
        :all => HTML_RELAXED[:attributes][:all] + ['name'],
        'iframe' => ['src', 'width', 'height', 'frameborder', 'allowfullscreen', 'align'],
        'audio' => HTML_RELAXED[:attributes]['audio'] + ['src', 'crossorigin', 'preload', 'autoplay', 'mediagroup', 'loop', 'muted'],
        'source' => HTML_RELAXED[:attributes]['source'] + ['media'],
        'object' => ['type', 'data', 'height', 'width', 'typemustmatch', 'form', 'classid', 'codebase'],
        'param' => ['value'],
        'embed' => [
                    'src', 'type', 'width', 'height',
                    'flashvars', 'base', 'hidden', 'target',
                    'seamlesstabbing', 'allowfullscreen', 'swliveconnect', 'pluginspage', 'allowscriptaccess',
                    'autostart', 'loop', 'playcount', 'volume', 'controls', 'controller', 'pluginurl', 'mastersound',
                    'startime', 'endtime', 'vspace', 'hspace', 'palette'
                    ],
        'video' => ['src', 'width', 'height', 'crossorigin', 'poster', 'preload', 'autoplay', 'mediagroup', 'loop', 'muted', 'controls'],
        'track' => ['kind', 'src', 'srclang', 'label', 'default'],
        'font' => HTML_RELAXED[:attributes]['font'] + ['size', 'face']
      }.merge(HTML_RELAXED[:attributes].except('object','param','embed','video','audio','source','track','font', :all)),

      :protocols => {
        'img' => { 'src' => HTML_RELAXED[:protocols]['img']['src'] + ['data', 'cid'] },
        'embed' => {'src'  => ['http', 'https']},
        'video' => {'src'  => ['http', 'https']},
        'iframe' => {'src'  => ['http', 'https', :relative]}
      }.merge(HTML_RELAXED[:protocols].except('img')),
      :remove_contents => HTML_RELAXED[:remove_contents],
      :transformers => lambda do |env|
        node      = env[:node]
        
        return if env[:is_whitelisted] || !node.element? || ARTICLE_WHITELIST[:elements].exclude?(node.name)

        if node.name == 'iframe'
          uri = URI.parse(node['src'])
          if uri.host.blank? || uri.host == Account.current.full_domain || Account.current.portals.pluck(:portal_url).compact.include?(uri.host)
            node.unlink
            return
          end
        end
        # Unlink object's data attribute if it contains baseX encoding, script
        node.attributes['data'].unlink if Sanitize::CustomConfig.unlink_object_data_attribute?(node)
        data_attrs = node.attribute_nodes.select{|a_n| a_n.name =~ /^data-/ }
        
        return if data_attrs.empty?
        
        Sanitize.clean_node!(node, {
          :elements => ARTICLE_WHITELIST[:elements],
          :attributes => ARTICLE_WHITELIST[:attributes].merge({node.name => (ARTICLE_WHITELIST[:attributes][node.name] || []) + data_attrs.collect(&:name) }),
          :protocols => ARTICLE_WHITELIST[:protocols],
          :remove_contents => ARTICLE_WHITELIST[:remove_contents]
        })
        
        {:node_whitelist => [node]}
      end
    }

    CONTENT_FIELD_WHITELIST = {
      elements: %w[h1 h2 h3 h4 p div b i font a u ul li ol br span blockquote hr],
      remove_contents: %w[script math svg],
      attributes: {
        all: %w[style color id],
        'a' => %w[href hreflang name rel title target],
        'ul' => %w[type]
      },

      add_attributes: {
        'a' => {
          'rel' => 'noreferrer noopener' # Intended for security purpose, should add if links are allowed to open in new tab.
        }
      },
      protocols: {
        'a' => { 'href' => ['ftp', 'http', 'https', 'mailto', 'sip', 'tel', 'callto', 'labtech', :relative], 'target' => ['_blank', '_self', '_parent', '_top', :relative] }
      }
    }

    IMAGE_RELAXED = {
      :elements => %w[
        a abbr acronym address audio b bdo blockquote br caption cite code col colgroup dd del details dfn dl div
        dt em font figcaption figure h1 h2 h3 h4 h5 h6 hgroup hr i img ins kbd li mark
        ol p pre q rp rt ruby s samp section summary small strike strong sub sup table tbody td
        tfoot th thead time tr tt u ul var wbr span source video
      ],
      remove_contents: %w[style title script math svg],
      :attributes => {
        :all         => ['dir', 'lang', 'title', 'style', 'id', 'align', 'class', 'rel'],
        # We've added support for specific data attributes to anchor tag to open side modals and perform JS actions in ember FE.
        # To do this we need identify the type of activity content and also have the id of the content which we need to make an API call.
        # Example: To open email communication side modal when email activities link is clicked, ember FE will identify that this is an email communication activity
        # and make API call to email communications API with the ID present in the data-activity-transition-id attribute to get the email content and open the respective side modal.
        # Sample anchor tag with these data attributes: <a data-activity-transition-type="email_communications" data-activity-transition-id="16" rel="noreferrer">Sample</a>
        # data-freddy-generated div is used to track the replies/notes created using the Freddy generated response.
        # contenteditable, data-at-mentioned-user-id, data-at-mentioned-user-email are used for @mention capability in ticket conversations
        'a'          => %w[href target data-activity-transition-type data-activity-transition-id contenteditable data-at-mentioned-user-id data-at-mentioned-user-email],
        'blockquote' => ['cite',"class"],
        'col'        => ['span', 'width'],
        'colgroup'   => ['span', 'width'],
        'del'        => ['cite', 'datetime'],
        'img'        => ['align', 'alt', 'height', 'src', 'width', 'class', 'data-id', 'data-height','data-store-type'],
        'ins'        => ['cite', 'datetime'],
        'ol'         => ['start', 'reversed', 'type'],
        'q'          => ['cite'],
        'table'      => ['summary', 'width', 'border', 'cellspacing', 'cellpadding'],
        'td'         => ['abbr', 'axis', 'colspan', 'rowspan', 'width'],
        'th'         => ['abbr', 'axis', 'colspan', 'rowspan', 'scope', 'width'],
        'time'       => ['datetime', 'pubdate'],
        'ul'         => ['type'],
        'div'        => %w(class data-freddy-generated),
        'source'     => ['src', 'type'],
        'audio'      => ['controls', 'width', 'height'],
        'video'      => ['src', 'width', 'height', 'crossorigin', 'poster', 'preload', 'autoplay', 'mediagroup', 'loop', 'muted', 'controls'],
        'pre'        => ['rel','code-brush'],
        'font'       => ['color']
      },
      :add_attributes => {
        'a' => {'rel' => 'noreferrer'}
      },
      :protocols => {
        'a'          => {'href' => ['ftp', 'http', 'https', 'mailto', 'tel', 'callto', 'labtech', :relative],'target' => ['_blank','_self','_parent','_top',:relative]},
        'blockquote' => {'cite' => ['http', 'https', :relative]},
        'del'        => {'cite' => ['http', 'https', :relative]},
        'img'        => {'src'  => ['http', 'https', :relative,'cid']},
        'ins'        => {'cite' => ['http', 'https', :relative]},
        'q'          => {'cite' => ['http', 'https', :relative]},
        'source'     => {'src'	=> ['http']}
      }
    }

    BODY_WHITELIST = IMAGE_RELAXED.deep_dup.tap { |config_hash| config_hash[:attributes].each { |_attr, value| value.delete_if { |val| (val.eql?'class') || (val.eql?'id') } } }
    SANITIZE_VIDEO_CONTENT = IMAGE_RELAXED.deep_dup.tap { |new_obj| new_obj[:elements].delete("video") && new_obj[:attributes].delete("video") }.deep_freeze
    POST_WHITELIST = {
      :elements => HTML_RELAXED[:elements] + ['iframe'],
      :attributes => {
        'iframe' => ['src', 'width', 'height', 'frameborder', 'allowfullscreen']
      }.merge(HTML_RELAXED[:attributes]),
      :protocols => {
        'iframe' => {'src'  => ['http', 'https', :relative]}
      }.merge(HTML_RELAXED[:protocols]),
      :remove_contents => HTML_RELAXED[:remove_contents],
      :transformers => lambda do |env|

        node      = env[:node]
        node_name = env[:node_name]

        return unless node_name == 'iframe'

        uri = URI.parse(node['src'])

        node.unlink if uri.host == Account.current.full_domain || Account.current.portals.map(&:portal_url).compact.include?(uri.host)
      end
    }
	end
end