# frozen_string_literal: true
class Directory::Software < ActiveRecord::Base
  not_sharded
  include Search::V2::Utils
  include EmailServRequest::Validator
  include ::UtilityConcerns::CentralService

  self.table_name = 'software_directory'
  self.primary_key = :id

  IMAGE_TYPES = ['image/jpeg', 'image/png', 'image/svg+xml', 'image/gif', 'image/tiff', 'image/bmp']
  ES_ATTRIBUTES = [ :name, :additional_data, :publisher_name, :is_suite ]
  TEXT_ATTRIBUTES = [ :alternate_names, :category, :description, :official_url ]

  attr_accessor :image_data

  serialize :additional_data, HashWithIndifferentAccess
  xss_sanitize  only: [:name, :publisher_name], plain_sanitizer: [:name, :publisher_name]

  validates_presence_of :name

  handle_record_not_unique(index: 'name', message: { name: :taken })

  validate :image_format, if: Proc.new { image_data.present? }
  validate :image_has_virus?, if: Proc.new { @data_parts.present? }
  after_commit :upload_image_to_s3, if: Proc.new { @decoded_image_data.present? }
  after_commit ->(obj) { obj.enqueue_es_v2_worker('update') }, on: :create
  after_commit ->(obj) { obj.enqueue_es_v2_worker('destroy') }, on: :destroy
  after_commit :update_es_doc, on: :update

  central_publishable central_target: :saas_software, blueprint: Software::SoftwareBlueprint

  TEXT_ATTRIBUTES.each do |attr|
    define_method("#{attr}=") do |value|
      if value.kind_of?(Array)
        self[:additional_data]["#{attr}"] = []
        value.each do |v|
          self[:additional_data]["#{attr}"] << RailsFullSanitizer.sanitize(v)
        end
      else
        self[:additional_data]["#{attr}"] = RailsFullSanitizer.sanitize(value)
      end
    end

    define_method("#{attr}") do
      additional_data["#{attr}"]
    end
  end

  def es_v2_data
    {
      id: id,
      account_id: 0,
      name: name,
      alternate_names: alternate_names,
      category: category,
      description: description,
      publisher_name: publisher_name,
      is_suite: is_suite?
    }
  end

  def update_es_doc
    enqueue_es_v2_worker('update') if previous_changes.slice(*ES_ATTRIBUTES).size > 0
  end

  def enqueue_es_v2_worker(action)
    doc_type = get_document_type(self)
    message = Search::V2::Utils.skeleton_message(doc_type, action, 0, Search::V2::Utils.message_uuid(event_uuid, payload_type(action)))
    params = {
      document_id: id,
      account_id: 0,
      klass_name: self.class.to_s,
      type: doc_type,
      action: action,
      data: es_v2_data
    }
    message["#{doc_type}_properties"].deep_merge!(params)
    GlobalSidekiqWorker.enqueue(SearchV2::SearchPoller, message)
  end

  def upload_image_to_s3
    res_obj = CloudAdapter::Storage.store(s3_path, @decoded_image_data, S3_CONFIG[:assets_cdn_bucket], { content_type: @data_parts[:type], acl: 'public-read', region: PodConfig['GLOBAL_REGION'] })
    return if res_obj&.etag.present?
    additional_data[:logo_uploaded] = false
    update_column(:additional_data, additional_data)
  end

  def split_base64(uri)
    @data_parts = {
      type: $1, # "image/png"
      encoder: $2, # "base64"
      data: $3, # data string
      extension: $1.split('/')[1] # "png"
    } if uri.match(/^data:(.*?);(.*?),(.*)$/)
  end

  def s3_path
    "data/directory/software/#{Rails.env}/original/#{name}"
  end

  def temporary_file_path
    "/tmp/#{name}.#{@data_parts[:extension]}"
  end

  def create_temp_file
    @decoded_image_data = Base64.decode64(@data_parts[:data])
    File.open(temporary_file_path, 'wb') do |f|
      f.write(@decoded_image_data)
      f.close
    end
  end

  def image_format
    split_base64(image_data)
    errors.add(:base, 'Invalid logo image found.') and return false unless @data_parts && IMAGE_TYPES.include?(@data_parts[:type])
  end

  def image_has_virus?
    create_temp_file
    result = (is_attachment_has_virus?("#{name}.#{@data_parts[:extension]}": Faraday::UploadIO.new(temporary_file_path, @data_parts[:type])))[0]
    File.delete(temporary_file_path)

    if result['Result'].eql?(VIRUS_FOUND)
      errors.add(:base, 'Virus found with image.') and return false
    elsif result['Result'].eql?(NOT_PROCESSED)
      Rails.logger.tagged(:SCAN) { Rails.logger.info("#{name} : #{@data_parts[:type]}") } and return false
    else
      additional_data[:logo_uploaded] = true
    end
  end

  def cdn_logo_url
    AssetHelper.cdn_url(s3_path) if additional_data[:logo_uploaded]
  end

  def self.get_name_map
    MemoizeUntil.day(:software_id_vs_names) do
      find_each.each_with_object({}) do |rec, hash|
        hash[rec.name.downcase] = rec.id
        rec.alternate_names.each do |alternate_name|
          hash[alternate_name.downcase] = rec.id
        end
      end
    end
  end
end
