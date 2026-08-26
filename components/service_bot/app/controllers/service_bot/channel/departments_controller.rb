# frozen_string_literal: true

class ServiceBot::Channel::DepartmentsController < ::DepartmentsController
  include ServiceBotConcern
  include ServiceBot::PaginationConcern

  def index
    @response_data = channel_response(payload: departments_json)
    render '/response', status: :ok
  end

  private

  def departments_json
    Itil::DepartmentBlueprint.render_as_hash(departments, view: :support, root: :departments)
  end

  def scoper
    current_user.agent? ? current_account.departments : current_user.departments
  end

  def departments
    paginate_items(scoper)
  end
end
