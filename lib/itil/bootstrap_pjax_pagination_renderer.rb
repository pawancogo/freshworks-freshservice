class Itil::BootstrapPjaxPaginationRenderer < BootstrapPaginationRenderer
	
	protected

	def html_container(html)
		tag :div, tag(:ul, html), :class => 'pagination pagination-centered pjax-pagination'
	end

	def link(text, target, attributes = {})
		if target.is_a? Integer
		  attributes[:rel] = rel_value(target)
		  target = url(target)
		end

		@template.link_to(target, attributes.merge(remote: true, data: { type: :html,
		    element: @options[:target], loading_target: @options[:loading_target] })) do
		  text.to_s.html_safe
		end
	end
end