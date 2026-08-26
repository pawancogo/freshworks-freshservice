# module ApplicationHelper

module Itil::ItilHelperMethods

  def auto_complete(options, mod, search_term)
     items = current_account.send(mod).where(["name like ? ", "%#{search_term}%"]).limit(30)
     r = {:results => items.map {|i| Hash[options.map {|e|[e ,i[e]]} ]} }
  end

   def due_status(task)
     if task.completed?
      I18n.t('itil.task.closed_at', time_words: distance_of_time_in_words(Time.zone.now, task.closed_at)).html_safe
     elsif task.ola_paused?
       I18n.t('itil.task.ola_paused_at', time_words: distance_of_time_in_words(Time.zone.now, task.ola_timer_stopped_at))
     else
      status = (Time.zone.now > task.due_date) ? 'already_overdue' : 'due_in'
      I18n.t("itil.task.#{status}", time_words: distance_of_time_in_words(Time.zone.now, task.due_date))
     end
   end

   # fr_task_due_status performs same function as due_status but for freshrelease tasks
   def fr_task_due_status(fr_task)
    return '' if !fr_task['resolved'] && !fr_task['due_by']
    if fr_task['resolved']
      t('itil.task.closed_at', time_words: distance_of_time_in_words(Time.now, fr_task['resolved_at'])).html_safe
    else
      status = (Time.now > fr_task['due_by']) ? 'already_overdue' : 'due_in'
      t("itil.task.#{status}", time_words: distance_of_time_in_words(Time.now, fr_task['due_by'])).html_safe
    end
   end

   # returns the taskable(ticket, problem, change, release, project) url of tasks
   # returns url of the project of a freshrelease task when taskable_display_id is specified with project key, taskable_type is specified as 'Freshrelease' and base fr url is provided as a hash as parameters
   def taskable_url(taskable_display_id, taskable_type, additional_info = {})
    case taskable_type
    when 'Freshrelease'
      fr_entity_base_url + taskable_display_id
    when 'Project'
      project_path(id: taskable_display_id)
    when 'Helpdesk::Ticket', 'Helpdesk::ArchivedDB::Ticket'
      "/helpdesk/tickets/#{taskable_display_id}"
    else
      "/itil/#{taskable_type.demodulize.pluralize.downcase}/#{taskable_display_id}"
    end
   end

  def freshrelease_filter_api_params(filter, freshrelease_user_id)
    case filter
    when :duetoday
      {
        'query_hash' => {
          '0' => { 'condition' => 'owner_id', 'operator' => 'is_in', 'value' => freshrelease_user_id },
          '1' => { 'condition' => 'due_by', 'operator' => 'is_in_the_range', 'value' => [Time.zone.now.beginning_of_day.to_s, Time.zone.now.end_of_day.to_s].join(',') },
          '2' => { 'condition' => 'resolved', 'operator' => 'is', 'value' => '0' }
        },
        'sort' => 'due_by',
        'sort_type' => 'desc'
      }
    when :upcoming
      {
        'query_hash' => {
          '0' => { 'condition' => 'owner_id', 'operator' => 'is_in', 'value' => freshrelease_user_id },
          '1' => { 'condition' => 'due_by', 'operator' => 'is_after', 'value' => Time.zone.now.to_s },
          '2' => { 'condition' => 'resolved', 'operator' => 'is', 'value' => '0' }
        },
        'sort' => 'due_by',
        'sort_type' => 'asc'
      }
    when :overdue
      {
        'query_hash' => {
          '0' => { 'condition' => 'owner_id', 'operator' => 'is_in', 'value' => freshrelease_user_id },
          '1' => { 'condition' => 'due_by', 'operator' => 'is_before', 'value' => Time.zone.now.to_s },
          '2' => { 'condition' => 'resolved', 'operator' => 'is', 'value' => '0' }
        },
        'sort' => 'due_by',
        'sort_type' => 'desc'
      }
    when :completed
      {
        'query_hash' => {
          '0' => { 'condition' => 'owner_id', 'operator' => 'is_in', 'value' => freshrelease_user_id },
          '1' => { 'condition' => 'resolved', 'operator' => 'is', 'value' => '1' }
        },
        'sort' => 'due_by',
        'sort_type' => 'desc'
      }
    end
  end

   def visible_page_numbers(options,current_page,total_pages)
     inner_window, outer_window = options[:inner_window].to_i, options[:outer_window].to_i
     window_from = current_page - inner_window
     window_to = current_page + inner_window

     # adjust lower or upper limit if other is out of bounds
     if window_to > total_pages
       window_from -= window_to - total_pages
       window_to = total_pages
     end
     if window_from < 1
       window_to += 1 - window_from
       window_from = 1
       window_to = total_pages if window_to > total_pages
     end

     visible   = (1..total_pages).to_a
     left_gap  = (2 + outer_window)...window_from
     right_gap = (window_to + 1)...(total_pages - outer_window)
     visible  -= left_gap.to_a  if left_gap.last - left_gap.first > 1
     visible  -= right_gap.to_a if right_gap.last - right_gap.first > 1

     visible
   end

  def shortcut_options(key)
    key = 'pagination.'+key
    options = "data-keybinding='#{shortcut(key)}' data-highlight='true'"
    options
  end

   def itil_pagination_html(url,options,full_pagination=false)
     prev = 0
     current_page = options[:current_page]
     per_page = options[:per_page]
     no_of_pages = options[:total_pages]
     visible_pages = full_pagination ? visible_page_numbers(options,current_page,no_of_pages) : []
     content = ""
     content << "<div class='toolbar_pagination_full'>" if full_pagination
     search_param = options[:search_term] ? "&term=#{URI.encode_www_form_component(CGI.unescapeHTML(options[:search_term]))}" : ""

     if current_page == 1
       content << "<span class='disabled prev_page'><i class='ficon-chevron-previous'></i>#{options[:previous_label]}</span>"
     else
       content << "<a class='prev_page' href='#{url}?page=#{(current_page-1)}#{search_param}' title=#{I18n.t('previous')} #{shortcut_options('previous') unless full_pagination}><i class='ficon-chevron-previous'></i>#{options[:previous_label]}</a>"
     end

     visible_pages.each do |index|
       # detect gaps:
       content << '<span class="gap">&hellip;</span>' if prev and index > prev + 1
       prev = index
       if( index == current_page )
         content << "<span class='current'>#{index}</span>"
       else
         content << "<a href='#{url}?page=#{index}#{search_param}' rel='next'>#{index}</a>"
       end
     end

     if current_page == no_of_pages
       content << "<span class='disabled next_page'>#{options[:next_label]}<i class='ficon-chevron-next'></i></span>"
     else
       content << "<a href='#{url}?page=#{(current_page+1)}#{search_param}' class='next_page' rel='next' title=#{I18n.t('next')} #{shortcut_options('next') unless full_pagination}>#{options[:next_label]}<i class='ficon-chevron-next'></i></a>"
     end

     content << "</div>" if full_pagination
     content
   end

    def virtual_machine_view(c_value)
      arr= []
      fields = Cmdb::VirtualMachine::VIRTUAL_MACHINE_FIELDS
      fields.each do |k,v|
        if k.to_s == "cpu"
          str = "<div class='vm_group clearfix'>"
          str << generateVMFields(v,c_value)
          str << "</div>"
          arr << "<div class='vm_group_title'>CPU -</div>" << str
        elsif k.to_s == "memory"
          str = "<div class='vm_group clearfix'>"
          str << generateVMFields(v,c_value)
          str << "</div>"
          arr << "<div class='vm_group_title'>Memory -</div>" << str
        else
          str = "<div class='vm_main'>"
          str << generateVMFields(v,c_value)
          str << "</div>"
          arr << str
        end
      end
      # c_value.each do |k,v|
      #   if v.present? && fields[k.to_sym].present?
      #     str = "<span>#{content_tag(:label, fields[k.to_sym].to_s+":")} #{content_tag(:span, v)},&nbsp;</span>"
      #     arr <<  str
      #   end
      # end
      arr.join.strip
    end

    def generateVMFields(fields, values)
      arr = []
      fields.each do |field_sym,field_name|
        str = "<span>#{content_tag(:label, field_name+":")} #{content_tag(:span, values[field_sym])},&nbsp;</span>" unless values[field_sym].blank?
        arr << str
      end
      arr.join.strip.chomp(",&nbsp;</span>") << "</span>"
    end

    def attachment_unlink_path(attachment, note_id = nil)
      helpdesk_attachment_path(attachment)
    end

    def get_cmdb_cls(cmdb_item, css = "")
      unless @class_arr
        @class_arr = {}
      end
      if @class_arr.include? cmdb_item.ci_type_id
        css = escape_quotes(@class_arr[cmdb_item.ci_type_id])
      else
        ci_type = Cmdb::CiType.find_from_cache({id: cmdb_item.ci_type_id})
        if ci_type.ancestry
          ancestry = ci_type.ancestry.split("/")
          ancestry.each do |elem|
            css << escape_quotes("#{Cmdb::CiType.find_from_cache({id: elem.to_i}).label.downcase} ")
          end
        end
        css << escape_quotes(ci_type.label.downcase)
        @class_arr[cmdb_item.ci_type_id] = css
      end
      css += " deleted" if cmdb_item.deleted
      css
    end

    def get_department_heads
      department_head = @ticket.department_head

      head = [[(department_head.name.to_s << "<" << department_head.email.to_s << ">").to_s.html_safe, department_head.id.to_s]] if 
                department_head && department_head.email.present?

      head || []
    end

    def check_for_google_calendar(form_builder, task)
      installed_app = current_account.installed_app_data(:google_calendar)
      content = ""
      if installed_app && installed_app.configs_allow_task
        integrated_resource = task.integrated_resources.find_by(installed_application_id: installed_app.id).nil? if task.id
        content = form_builder.check_box_tag("addtogoogle", t('integrations.google_calendar.add').html_safe, task.id ? !integrated_resource : true)
        content << "<span> #{t('integrations.google_calendar.add')}</span>".html_safe
      end 
      content
    end

    def can_add_bomgar?(ci)
      ci.is_active? && ci.hardware? && ci.is_computer? && ci.hostname.present?
    end

  # Returns a valid duration boundary to be set for subtasks, based on the given parent task duration
  def get_available_task_range min, max, start=nil, due=nil
    start = start ? DateTime.parse(start.to_s) : Time.zone.now
    due = due ? DateTime.parse(due.to_s) : (start + 1.week)
    min = DateTime.parse(min)
    max = DateTime.parse(max)

    if min && max
      if start >= min && start <= max
        due = max if(due > max)
      else
        start = min
        due = start + 1.week
        due = max if(due > max)
      end
    end

    return { :start => format_task_range(start.to_s), :due => format_task_range(due.to_s), :min => format_task_range(min.to_s), :max => format_task_range(max.to_s) }
  end

  def acc_date_format date, format=:short_account_date
    return if date.blank?
    format_task_date(DateTime.parse(date), {:format => format, :include_year => true})  # Itil::ItTasksHelper 
  end

  def attachment_editable?(mod, edit_priv = nil)
    is_attachment_locked = mod.is_a?(Itil::Change) ? mod.description_locked? : false
    edit_priv = edit_privilege?(mod) if edit_priv.blank?
    edit_priv && !is_attachment_locked
  end
      
  # Returns default attachment image along with the file extension
  def form_attachment attachment
    output = ""
    extname = attachment['content_file_name'].split('.')[-1] || ""
    if extname != "" && extname.size <= 4
      output << content_tag( :div, content_tag( :span, extname ,:class => "file-type"), :class => 'attachment-type')
    else
      output << content_tag( :div, content_tag( :span ), :class => 'attachment-type')
    end
    output.html_safe
  end

  def format date, include_year=false
    return unless date
    formated_date(DateTime.parse(date), {:format => :short_day_separated, :include_year => include_year})
  end

   private

   def format_task_range date
     acc_date_format(date, :short_account_date_with_time)
   end

end
