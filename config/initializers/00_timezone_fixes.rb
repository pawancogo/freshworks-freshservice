# frozen_string_literal: true
#
# Timezone mapping fixes for Rails 7.0
#
# Kazakhstan unified to a single timezone (UTC+5) on March 1, 2024.
# Both Astana and Almaty now use Asia/Almaty (UTC+5).
#
# In Rails 7.0, ActiveSupport incorrectly maps 'Astana' to 'Asia/Dhaka' (UTC+6).
# This was fixed in Rails 7.2+ where 'Astana' correctly maps to 'Asia/Almaty'.
#
# This initializer provides a temporary fix until we upgrade to Rails 7.2+.
# Once upgraded to Rails 7.2+, this file can be safely removed.

# Override the incorrect mapping in Rails 7.0
ActiveSupport::TimeZone::MAPPING['Astana'] = 'Asia/Almaty'
