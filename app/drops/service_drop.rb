class ServiceDrop < BaseDrop
  include Rails.application.routes.url_helpers

  def initialize(mod,source)
    @mod = mod
    @source = source
  end

  def get_portal_host
    ( Portal.current && !Portal.current.main_portal ) ? Portal.current.portal_url : account.host
  end

  def get_portal_protocol
    Portal.current ? Portal.current.url_protocol : account.url_protocol
  end

  #Method to retrive the attribute value as a method
  %w(title description dependency_title dependency).each { |attribute|
    define_method(attribute) { @source[attribute] }
  }

  #Method to retrive the date attribute value as a method
  %w(start_date end_date due_date).each { |attribute|
    define_method(attribute) do |arg=nil|
      date_format = @mod.eql?("project") ? :short_account_date : :short_day_with_time_and_zone
      in_user_time_zone(Time.zone.parse(@source[attribute]), date_format) 
    end
  }

  #Method to retrive the user attribute value as a method
  %w(user_id owner_id).each { |attribute|
    define_method(attribute.chomp("_id")) { account.users.find_by(id: @source[attribute]) if @source[attribute] }
  }
  
  #Status and priority keys will be default en.yml. So only keys are sent from service side.
  #considering task reminder notification user can also change is language before triggering mail so key is sent.
  def status
    ProjectConstants::translate_status_name(@source['status'])
  end

  def priority
    ProjectConstants::translate_priority_name(@source['priority'])
  end

  def account
    @account ||= Account.current
  end

  def id
    (@mod.eql?("project") ? "PRJ-" : "TSK-") + @source["display_id"].to_s
  end

  def url
    send("project_url", {:id => (@mod.eql?("project") ? @source["display_id"] : taskable.source['display_id']), :host => account.host, :protocol=> account.url_protocol})
  end

  def portal_url
    send("project_url", {:id => (@mod.eql?("project") ? @source["display_id"] : taskable.source['display_id']), :host => get_portal_host, :protocol=> get_portal_protocol})
  end

  def taskable
    @project ||= ServiceDrop.new "project", @source["project"]
  end

  # below methods are used to handle the placeholders of task
  def agent
    owner
  end

  def subject
    title
  end

  def name
  end

  def group
    Group.new
  end

end
