# frozen_string_literal: true
require 'lib/activities_log/transformers/activities_helper.rb'
module ActivitiesLog::Transformers::AssetActivitiesHelper
  include ActivitiesLog::Transformers::ActivitiesHelper

  def get_module_name
    :asset
  end
end
