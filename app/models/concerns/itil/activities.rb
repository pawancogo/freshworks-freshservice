# frozen_string_literal: true
module Itil
  module Activities
	extend ActiveSupport::Concern

	included do
		after_commit :activity_on_create, on: :create
		after_commit :activity_on_update, on: :update
		before_destroy :activity_on_destroy
	end

	private
	
	def activity_on_create
		if logged_user_initial?
			create_activity(:logged_user_initial)
		else
			create_activity(:initial) 
		end
		create_activity(:problem_id) if model_changes.key?(:problem_id)
	end

	def activity_on_update
		self.model_changes.each_key { |attr| create_activity(attr.to_sym) } if activity_v1_callback_conditions?
	end

	def activity_on_destroy
		create_activity(:destroyed)
	end

	def logged_user_initial?
		false
	end

	def activity_v1_callback_conditions?
		true
	end

	def create_activity(key)
		newrelic_begin_rescue {
			model_data_hash = self.activity_data_hash
			return unless model_data_hash.key?(key)
			if (key.eql?(:category) || key.eql?(:sub_category) || key.eql?(:item_category)) && self.public_send(key).blank?
				return
			end

			activity_hash = model_data_hash[key]
			model_obj = activity_hash.key?(:log_for) ? activity_hash[:log_for] : self
			# The log_for key contains the instance for which the activity log is to be added, if the key is absent add it to 'self'
			create_log(model_obj, activity_hash)
			# The self_log_hash key specifies if activity log should be made for the invoking model too. It also has the required data for log
			if activity_hash.key?(:self_log_hash)
				activity_hash.merge!(activity_hash[:self_log_hash])
				model_obj = activity_hash[:self_log_hash].key?(:log_for) ? activity_hash[:self_log_hash][:log_for] : self
				create_log(model_obj, activity_hash)
			end
		}
	end

	def create_log(model_obj, data_hash)
		model_obj.activities.create(
			description: data_hash[:description],
			short_descr: data_hash[:short_desc],
			user: data_hash[:owner],
			activity_data: data_hash[:activity_data]
		) if (model_obj && data_hash[:owner])
  end
  end
end