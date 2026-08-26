# frozen_string_literal: true

module Google::PeopleApi::Constants
  CONTACT_GROUPS_BASE_URL = 'https://people.googleapis.com/v1/contactGroups'
  CONTACT_GROUPS_BATCH_GET_URL = "#{CONTACT_GROUPS_BASE_URL}:batchGet"

  CONTACT_BASE_URL = 'https://people.googleapis.com/v1'
  CONTACT_CREATE_URL = "#{CONTACT_BASE_URL}/people:createContact"
  CONTACT_UPDATE_URL = "#{CONTACT_BASE_URL}/%{contact_resource_name}:updateContact"
  CONTACT_DELETE_URL = "#{CONTACT_BASE_URL}/%{contact_resource_name}:deleteContact"
  CONTACT_BATCH_CREATE_URL = "#{CONTACT_BASE_URL}/people:batchCreateContacts"
  CONTACT_BATCH_UPDATE_URL = "#{CONTACT_BASE_URL}/people:batchUpdateContacts"
  CONTACT_BATCH_DELETE_URL = "#{CONTACT_BASE_URL}/people:batchDeleteContacts"

  PEOPLE_CONNECTIONS_URL = "#{CONTACT_BASE_URL}/people/me/connections"
  PEOPLE_BATCH_GET_URL = "#{CONTACT_BASE_URL}/people:batchGet"

  ALLOWED_PERSON_FIELDS = %w[addresses ageRanges biographies birthdays calendarUrls clientData coverPhotos emailAddresses events externalIds genders imClients interests locales locations memberships metadata miscKeywords names nicknames occupations organizations phoneNumbers photos relations sipAddresses skills urls userDefined].freeze
  PERSON_FIELDS = 'addresses,ageRanges,biographies,birthdays,calendarUrls,clientData,coverPhotos,emailAddresses,events,externalIds,genders,imClients,interests,locales,locations,memberships,metadata,miscKeywords,names,nicknames,occupations,organizations,phoneNumbers,photos,relations,sipAddresses,skills,urls,userDefined'
  UPDATE_PERSON_FIELDS = 'addresses,biographies,birthdays,calendarUrls,clientData,emailAddresses,events,externalIds,genders,imClients,interests,locales,locations,memberships,miscKeywords,names,nicknames,occupations,organizations,phoneNumbers,relations,sipAddresses,urls,userDefined'
  CONTACT_SOURCE = 'READ_SOURCE_TYPE_CONTACT'
end
