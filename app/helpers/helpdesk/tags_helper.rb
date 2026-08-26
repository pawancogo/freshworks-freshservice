module Helpdesk::TagsHelper

  def sort_menu
    %(
      <div class="fd-menu hide" id="SortMenu">
        <div class="contents">
          <a class="wf_order tag_sort" href="#" data-wf-order="activity" >
            #{t('.usage')}
          </a>
          <a class="wf_order tag_sort" href="#" data-wf-order="name" >
            #{t('.name')}
          </a>
          <span class="seperator"></span>
          <a class="wf_order_type tag_sort_type" href="#" data-wf-order-type="asc" >
             #{t('.asc')}
          </a>
          <a class="wf_order_type tag_sort_type" href="#" data-wf-order-type="desc" >
             #{t('.desc')}
          </a>
        </div>
      </div>
      <a class="drop-right nav-trigger" href="#" menuid="#SortMenu">
        #{t('ticket.sort_by')} <b class="current_sort">  #{t('.usage')} </b>
      </a>
    ).html_safe
  end

  def current_tag_sort_order
     params[:sort] || cookies[:tag_sort_key] ||  "activity_desc"
  end
 
  def tag_search_text
    return @tags.first.name if params[:tag_id].present? and @tags.present?
    params[:name] || ""
  end

  def tagged_module tag, dom_type, mod_count
    case dom_type
    when "Tickets"
      render partial: 'tag_count', locals: {
        tag: tag,
        count: mod_count,
        plurals: [ I18n.t('helpdesk.tags.tag.ticket'), I18n.t('helpdesk.tags.tag.tickets')],
        type: 'Helpdesk::Ticket',
        dom_type: dom_type,
        link: Ticket::PathHelper.list_url_for('tags', tag)
      }
    when "Articles"
      render partial: 'tag_count', locals: {
        tag: tag,
        count: mod_count,
        plurals: [ I18n.t('helpdesk.tags.tag.article'), I18n.t('helpdesk.tags.tag.articles')],
        type: 'Solution::Article',
        dom_type: dom_type,
        link: ""
      }
    when "Customers"
      render partial: 'tag_count', locals: {
        tag: tag,
        count: mod_count,
        plurals: customers_label,
        type: 'User',
        dom_type: dom_type,
        link: WorkspaceStrategies::Helpers::Contact.fetch('tags_filter_url') % { tag_id: tag.id.to_s }
      }
    end
  end

  def customers_label
    [msp_enabled? ? I18n.t('helpdesk.tags.tag.contact') : CustomTranslate.by_strategy('helpdesk.tags.tag.requester'), msp_enabled? ? I18n.t('helpdesk.tags.tag.contacts') : CustomTranslate.by_strategy('helpdesk.tags.tag.requesters')]
  end

  def tag_link tag
   link_to(tag.name, { :controller=>"itil/requesters/filter/all", :tag => tag.id.to_s })
  end
end
