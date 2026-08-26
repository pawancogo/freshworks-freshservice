require 'will_paginate/array'

WillPaginate::ViewHelpers.pagination_options = {
      :class          => 'pagination',
      :previous_label => nil,#Please don't update the label here as this will not translate the labels. Instead add/change it in will_paginate.previous_label, will_paginate.next_label
      :next_label     => nil,#Please don't update the label here as this will not translate the labels. Instead add/change it in will_paginate.previous_label, will_paginate.next_label
      :inner_window   => 4, # links around the current page
      :outer_window   => 1, # links around beginning and end
      :separator      => ' ', # single space is friendly to spiders and non-graphic browsers
      :param_name     => :page,
      :params         => nil,
      :renderer       => 'BootstrapPaginationRenderer',
      :page_links     => true,
      :container      => true
    }