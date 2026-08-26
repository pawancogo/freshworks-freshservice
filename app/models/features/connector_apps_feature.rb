# frozen_string_literal: true
class ConnectorAppsFeature < Features::Feature
  after_destroy_commit :stop_workato_recipes

  def stop_workato_recipes
    client.stop_all_recipes
  end

  private

  def client
    Workato::Client.new
  end
end
