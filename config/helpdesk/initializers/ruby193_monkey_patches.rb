# This little guy is needed unless you want to define a helper for every single one of your controllers


# Finally, we have this innocuous looking patch.  Without it, queries like this: current_account.tickets.recent.count
# would instantiate AR objects all (!!) tickets in the account, not merely return a count of the recent ones.
# See https://rails.lighthouseapp.com/projects/8994/tickets/5410-multiple-database-queries-when-chaining-named-scopes-with-rails-238-and-ruby-192
# (The patch in that lighthouse bug was not, in fact, merged in).
# TODO-RAILS3 need to cross check
# module ActiveRecord
#   module Associations
#     class AssociationProxy
#       def respond_to_missing?(meth, incl_priv)
#         false
#       end
#     end
#   end
# end

#IN Ruby 1.9.0 Array.to_s or Hash.to_s allias methods for inspect where as in 1.8.7 to_s is uses join.
# class Array
#   def to_s
#     join
#   end
# end

# class Hash
#   def to_s
#     to_a.join
#   end
# end

# In order to have consistent behavior between Ruby 1.8.7 and Ruby 1.9.3, we created a class called CSVBridge, and use that instead of CSV or FasterCSV:
require 'csv'
class CSVBridge < CSV
end


# Drop this file in config/initializers to run your Rails project on Ruby 1.9.
# This is three separate monkey patches -- see comments in code below for the source of each. 
# None of them are original to me, I just put them in one file for easily dropping into my Rails projects.
# Also see original sources for pros and cons of each patch. Most notably, the MySQL patch just assumes
# that everything in your database is stored as UTF-8. This was true for me, and there's a good chance it's
# true for you too, in which case this is a quick, practical solution to get you up and running on Ruby  1.9.
#
# Andre Lewis 1/2010 
 
# encoding: utf-8
 


Encoding.default_external = Encoding::UTF_8
Encoding.default_internal = Encoding::UTF_8


# TODO-RAILS3 - need to force-encode attachment file's name to UTF-8
module ActionDispatch
  module Http
    module Parameters
      private

      def normalize_parameters(value)
        case value
        when Hash
          h = {}
          value.each { |k, v| h[normalize_parameters(k.dup)] = normalize_parameters(v) }
          h.with_indifferent_access
        when Array
          value.map { |e| normalize_parameters(e) }
        else
          value.force_encoding(Encoding::UTF_8) if value.respond_to?(:force_encoding)
          value
        end
      end

    end
  end
end

require 'date'

# Modify parsing methods to handle american date format correctly.
class << Date
  # American date format detected by the library.
  AMERICAN_DATE_RE = eval('%r_(?<!\d)(\d{1,2})/(\d{1,2})/(\d{4}|\d{2})(?!\d)_').freeze
  # Negative lookbehinds, which are not supported in Ruby 1.8
  # so by using eval, we prevent an error when this file is first parsed
  # since the regexp itself will only be parsed at runtime if the RUBY_VERSION condition is met.

  # Alias for stdlib Date._parse
  alias _parse_without_american_date _parse

  # Transform american dates into ISO dates before parsing.
  def _parse(string, comp=true)
    _parse_without_american_date(convert_american_to_iso(string), comp)
  end

  if RUBY_VERSION >= '1.9.3'
    # Alias for stdlib Date.parse
    alias parse_without_american_date parse

    # Transform american dates into ISO dates before parsing.
    def parse(string, comp=true)
      parse_without_american_date(convert_american_to_iso(string), comp)
    end
  end

  private

  # Transform american date fromat into ISO format.
  def convert_american_to_iso(string)
    unless string.is_a?(String)
      if string.respond_to?(:to_str)
        str = string.to_str
        unless str.is_a?(String)
          raise TypeError, "no implicit conversion of #{string.inspect} into String"
        end
        string = str
      else
        raise TypeError, "no implicit conversion of #{string.inspect} into String"
      end
    end
    string.sub(AMERICAN_DATE_RE){|m| "#$3-#$1-#$2"}
  end
end

# Modify parsing methods to handle american date format correctly.
class << DateTime
  # Alias for stdlib Date.parse
  alias parse_without_american_date parse

  # Transform american dates into ISO dates before parsing.
  def parse(string, comp=true)
    parse_without_american_date(convert_american_to_iso(string), comp)
  end
end

class Mysql2::Result
  def fetch_hash
    each(:as => :hash).first
  end
end

require 'acts_as_tenant/sidekiq'

module ActsAsTenant
  module Sidekiq
    class Server
      def call(worker_class, msg, queue)
          #this middleware is added due to workflow which is not using SidekiqWorker. 
          #Sidekiq perform_async does not include account_id in msg. Other sidekiq middlewares are not executed in this case
          args = msg["args"] && msg["args"].first
          if args && args.has_key?(:acts_as_tenant)
              ActsAsTenant.with_tenant Account.current do
                yield
              end
          else
            yield
          end
      end
    end
  end
end
