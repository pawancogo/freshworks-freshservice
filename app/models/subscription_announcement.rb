class SubscriptionAnnouncement < ActiveRecord::Base
  not_sharded
  self.primary_key = :id

	after_commit :clear_notifications_content, if: :product_notification?
	after_commit :update_timestamp, on: [:create, :update], if: :product_notification?

	serialize :criteria, Hash

	attr_accessor :ends_at_time, :starts_at_time, :close, :type

	NOTIFICATION_TYPES = [
		#type, key and select option value
		[:maintenance, 	1, 		"Maintenance Notification"],
		[:product, 		2, 		"Product Notification"]
	]

	NOTIFICATION_TYPE_BY_TOKEN	 =  Hash[NOTIFICATION_TYPES.map { |i| [i[0], i[1]] }]
	NOTIFICATION_TYPE_BY_OPTION	 =  Hash[NOTIFICATION_TYPES.map { |i| [i[2], i[1]] }]

	NOTIFICATION_TYPES_OPTIONS = NOTIFICATION_TYPE_BY_OPTION.each_pair {|k,v| [k,v] }
	#latest product notification limit
	NOTIFICATION_LIMIT = 3

	scope :maintenance_notifications, -> { 
    where(notification_type: NOTIFICATION_TYPE_BY_TOKEN[:maintenance]).order('updated_at DESC')
  } 

  scope :product_notifications, -> { 
    where(notification_type: NOTIFICATION_TYPE_BY_TOKEN[:product]).order('updated_at DESC') 
  }

  scope :latest_product_notifications, -> { 
    where(notification_type: NOTIFICATION_TYPE_BY_TOKEN[:product]).order('updated_at DESC').limit(NOTIFICATION_LIMIT)
  }
  scope :active_announcements_filter, -> {
    where("(starts_at is null or starts_at <= UTC_TIMESTAMP()) AND (ends_at is null or ends_at >= UTC_TIMESTAMP())")
  }

  def self.current_announcements(hide_time)
    where([ "starts_at <= UTC_TIMESTAMP() AND ends_at >= UTC_TIMESTAMP() 
 			and notification_type = ? ", NOTIFICATION_TYPE_BY_TOKEN[:maintenance] ]).scoping do
      hide_time.nil? ? last : where(["updated_at > ? OR starts_at > ?", hide_time, hide_time]).last
    end
  end
  def starts_at
		read_attribute_before_type_cast(:starts_at)
  end
  def ends_at
	read_attribute_before_type_cast(:ends_at)
  end

	private
		def clear_notifications_content
			Language.all_codes.each do |lang|
				key = MemcacheKeys.key(:product_notification, lang)
				MemcacheKeys.delete_from_cache(key)
			end
		end

		def product_notification?
			notification_type == NOTIFICATION_TYPE_BY_TOKEN[:product]
		end

		def update_timestamp
			$redis_others.set(Redis::RedisKeys::PRODUCT_NOTIFICATION, Time.now.to_i)
		end

end