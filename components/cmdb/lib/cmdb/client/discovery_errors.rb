# frozen_string_literal: true
module Cmdb
  module Client
    module DiscoveryErrors
	ERROR_CODES = [
    [:access_denied, 101],
    [:record_invalid, 201],
    [:record_not_found, 202],
    [:other_exceptions, 203],
    [:ci_type_identification, 204],
    [:ci_identification, 205],
    [:trashed_ci_update, 206],
    [:drop_data, 207],
    [:domain_not_found, 208],
    [:discovery_type_disabled, 209],
    [:discovery_type_deleted, 210]
  ]

  ERROR_CODES_BY_KEY = ERROR_CODES.each_with_object(e={}){|i| e[i[0]] = i[1]}
 
  class DiscoveryError < StandardError
	  def code
	 	  ERROR_CODES_BY_KEY[self.class.name.demodulize.underscore.gsub(/_error\z/,'').to_sym]
	  end
  end

  class CiTypeIdentificationError < DiscoveryError ; end
	class CiIdentificationError < DiscoveryError ; end
	class TrashedCiUpdateError < DiscoveryError ; end
  class DataTypeError < DiscoveryError ; end
  class DeletedUserError < DiscoveryError ; end
  class UserValidationError < DiscoveryError ; end
  class DomainNotFoundError < DiscoveryError ; end
  class MissingAuthorizationHeadersError < DiscoveryError ; end
  class ComputeAssetCreateError < DiscoveryError ; end
    end
  end
end
