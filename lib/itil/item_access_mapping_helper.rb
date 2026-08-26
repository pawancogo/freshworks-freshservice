module Itil::ItemAccessMappingHelper

  def fetch_groups_and_depts
    if params[:is_legacy]
      render json: collect_groups_and_depts
    else
      # For ember, the API will expect like hash of key & value pair.
      # Example: [{ groupName: "", options: { id: '', value, ''} }]
      render json: collect_groups_and_depts_with_key_value
    end
  end

  def fetch_groups_and_depts_autocomplete
    deps = current_account.departments.select("id, name").where("name like ?", "%#{params[:q]}%").limit(30)
    departments = deps.map { |i| { id: "d_#{i.id}", value: i.name } }

    rgs = current_account.requester_groups.select("id, name").where("name like ?", "%#{params[:q]}%").limit(30)
    requester_groups = rgs.map { |i| { id: "rg_#{i.id}", value: CGI.unescapeHTML(i.name) } }

    results = []
    results.push({ groupName: I18n.t('itil.requester_groups.requester_group'), options: requester_groups }) unless requester_groups.blank?
    results.push({ groupName: msp_content_change('itil.departments.title'), options: departments }) unless departments.blank?

    render :json => { :results => results }.to_json
  end

  private

    def collect_groups_and_depts
      groups_departments = []
      req_groups = Itil::RequesterGroup.get_requester_groups(current_account).map { |g| ["rg_#{g[0]}", CGI.unescapeHTML(g[1])] }
      groups_departments << [I18n.t('itil.requester_groups.requester_group'),req_groups]
      depts = Itil::Department.get_departments(current_account).map{|d| ["d_#{d[0]}", d[1]]}
      groups_departments << [msp_content_change('itil.departments.title'),depts]
      groups_departments
    end

    def collect_groups_and_depts_with_key_value
      groups_departments = []

      requester_groups = Itil::RequesterGroup.get_requester_groups(current_account).map { |g| { id: "rg_#{g[0]}", value:  CGI.unescapeHTML(g[1]) } }
      departments = Itil::Department.get_departments(current_account).map { |d| { id: "d_#{d[0]}", value: d[1] } }

      groups_departments << { groupName: I18n.t('itil.requester_groups.requester_group'), options: requester_groups } unless requester_groups.blank?
      groups_departments << { groupName: msp_content_change('itil.departments.title'), options: departments } unless departments.blank?

      groups_departments
    end
end