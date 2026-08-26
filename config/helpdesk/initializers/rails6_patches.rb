# frozen_string_literal: true

module ActiveModel
  # Rails 6 has changed the behavior of as_json to serialize timestamps as strings.
  # https://github.com/rails/rails/pull/31503
  #
  # To fix this error in code, we can do either of the following:
  #   1. Replace date objects with strings.
  #   2. If the date time object is definitely required instead of string, use `serializable_hash`
  #      instead of `as_json`. However, serializable_hash does not include root key.
  # Reference - lib/date_time_formatter.rb
  module Serializers
    module JSON
      def as_json(options = nil)
        root = if options && options.key?(:root)
          options[:root]
        else
          include_root_in_json
        end

        if root
          root = model_name.element if root == true
          { root => serializable_hash(options) }
        else
          serializable_hash(options)
        end
      end
    end
  end
end

# Rails 6 has changed the way error messages are generated.
# Only attributes of the base class are considered for error messages since the value
# is available to be used in the error message.
#
# To fix this error in code, we need to refactor all the error messages in our application to be added
# as symbols and let Rails message generation
# Instead of passing the message as strings, we need to pass symbols as the error code
# There are also instances where errors is set as a hash. Example: Change business rules
#
# ActiveModel::Error calculates the value of the attribute by directly reading from the object
# In case the attribute is not present, undefined method error will be thrown
#
# Other things around errors to be done later:
# - required and presence validator - both serve the same purpose but render different error messages
module ActiveModelErrorMessageOverrides
  def generate_message(attribute, type, base, options) # :nodoc:
    # Patch to handle custom messages
    return options[:message] if options[:message].present? && !options[:message].is_a?(Symbol)

    type = options.delete(:message) if options[:message].is_a?(Symbol)

    # Patch to allow any attribute
    value = if attribute != :base
      base.read_attribute_for_validation(attribute) rescue nil
    else
      nil
    end

    options = {
      model: base.model_name.human,
      attribute: base.class.human_attribute_name(attribute, { base: base }),
      value: value,
      object: base
    }.merge!(options)

    if base.class.respond_to?(:i18n_scope)
      i18n_scope = base.class.i18n_scope.to_s
      attribute = attribute.to_s.remove(/\[\d+\]/)

      defaults = base.class.lookup_ancestors.flat_map do |klass|
        [ :"#{i18n_scope}.errors.models.#{klass.model_name.i18n_key}.attributes.#{attribute}.#{type}",
          :"#{i18n_scope}.errors.models.#{klass.model_name.i18n_key}.#{type}" ]
      end
      defaults << :"#{i18n_scope}.errors.messages.#{type}"

      catch(:exception) do
        translation = I18n.translate(defaults.first, **options.merge(default: defaults.drop(1), throw: true))
        return translation unless translation.nil?
      end unless options[:message]
    else
      defaults = []
    end

    defaults << :"errors.attributes.#{attribute}.#{type}"
    defaults << :"errors.messages.#{type}"

    key = defaults.shift
    defaults = options.delete(:message) if options[:message]
    options[:default] = defaults

    I18n.translate(key, **options)
  end
end

ActiveModel::Error.singleton_class.prepend(ActiveModelErrorMessageOverrides)

# TODO: Cleanup after Ruby 2.7+ upgrade
# This is patched because, in the test-prof gem, there is a handling for Rails versions > 6 using
# the Array filter_map method. filter_map method is introduced only as part of Ruby 2.7
module TestProf
  module BeforeAll
    module Adapters
      module ActiveRecord
        class << self
          def all_connections
            Array.wrap(::ActiveRecord::Base.connection)
          end
        end
      end
    end
  end
end

# This code is already present in an updated oauth2 version
# But to upgrade, faraday needs to be upgraded. Can be cleaned up once the oauth gem version is bumped
module OAuth2
  class Response
    def content_type
        return nil unless response.headers

        ((response.headers.values_at('content-type', 'Content-Type').compact.first || '').split(';').first || '').strip.downcase
    end
  end
end

# In dynamic form gem, the default value of error_messages_for has been changed to error_explanation
# But we have configured styles for errorExplanation class. Hence patching this to change the defaults
# We are not able to change this in the code as the methods are internally called by ActionView
module ActionView
  module Helpers
    class FormBuilder
      def error_messages(options = {})
        super(options.merge!(id: 'errorExplanation', class: 'errorExplanation'))
      end
    end
  end
end

# Active Record after_commit and after_rollback callbacks will be executed in reverse order
# But in our code, we are expecting it to execute the order in which it is defined
# and we have dependency in later callbacks based on the update happening in earlier one
# so to maintain the order in the way it is defined, patching this
# https://effectiva.hr/en/blog/what-active-record-callbacks-are-registered-on-some-model (talks about order of callback execution)
module ActiveRecord
  module Transactions
    extend ActiveSupport::Concern

    module ClassMethods

      private

      def set_options_for_callbacks!(args, enforced_options = {})
        options = args.extract_options!.merge!(enforced_options)
        args << options

        if options[:on]
          fire_on = Array(options[:on])
          assert_valid_transaction_action(fire_on)
          options[:if] = Array(options[:if])
          options[:if].unshift(-> { transaction_include_any_action?(fire_on) })
        end
        if options.is_a?(Hash)
          options[:prepend] = true
        else
          args << { prepend: true }
        end
      end
    end
  end

  # In some tables we store the hash as yaml column currently, from Rails 5 for hash columns quote will raise exception
  # to avoid raising exception, added this patch
  # copied existing quote method of rails 5 and dump using YAML for cases not matching all cases given below

  module ConnectionAdapters
    module Quoting
      private
        def _quote(value)
          case value
          when String, Symbol, ActiveSupport::Multibyte::Chars
            "'#{quote_string(value.to_s)}'"
          when true       then quoted_true
          when false      then quoted_false
          when nil        then "NULL"
          # BigDecimals need to be put in a non-normalized form and quoted.
          when BigDecimal then value.to_s("F")
          when Numeric, ActiveSupport::Duration then value.to_s
          when Type::Binary::Data then quoted_binary(value)
          when Type::Time::Value then "'#{quoted_time(value)}'"
          when Date, Time then "'#{quoted_date(value)}'"
          when Symbol     then "'#{quote_string(value.to_s)}'"
          when Class      then "'#{value}'"
          else
            "'#{quote_string(Psych.dump(value, header: true))}'"
          end
        end
    end
  end
end

# Changing Compass Gradients to support CSS Variables. Currently they throw
# error when CSS Variables are used in gradients.
# Adding a Patch as Compass gem is no longer maintained.
# Changes: Added `starts_with?("var(--")` checks to allow CSS variables
# TODO Move this to a separate file - https://freshworks.freshrelease.com/ws/FS/tasks/FS-150731
module Compass::Core::SassExtensions::Functions::GradientSupport
  class ColorStop < Sass::Script::Value::Base
    def assert_legal_color!(color)
      unless Sass::Script::Value::Color === color ||
             Sass::Script::Tree::Funcall === color ||
             (Sass::Script::Value::String === color && color.value == "currentColor")||
             (Sass::Script::Value::String === color && color.value == "transparent") ||
             (Sass::Script::Value::String === color && color.value.starts_with?("var(--"))
        raise Sass::SyntaxError, "Expected a color. Got: #{color}"
      end
    end
    def self.color_to_svg_alpha(c)
      # svg doesn't support the "transparent" keyword; we need to manually
      # refactor it into "transparent black"
      if c.is_a?(Sass::Script::Value::String) && c.value == "transparent"
        0
      elsif c.is_a?(Sass::Script::Value::String) && c.value == "currentColor"
        1
      elsif c.is_a?(Sass::Script::Value::String) && c.value.starts_with?("var(--")
        1
      else
        c.alpha
      end
    end
  end
  module Functions
    def color_stops(*args)
      opts(list(args.map do |arg|
        if ColorStop === arg
          arg
        elsif Sass::Script::Value::Color === arg
          ColorStop.new(arg)
        elsif Sass::Script::Value::List === arg
          ColorStop.new(*arg.value)
        elsif Sass::Script::Value::String === arg && arg.value == "transparent"
          ColorStop.new(arg)
        elsif Sass::Script::Value::String === arg && arg.value == "currentColor"
          ColorStop.new(arg)
        elsif Sass::Script::Value::String === arg && arg.value.starts_with?("var(--")
          ColorStop.new(arg)
        else
          raise Sass::SyntaxError, "Not a valid color stop: #{arg.class.name}: #{arg}"
        end
      end, :comma))
    end
  end
end

# patching this to enable query logging in :info mode
# currently, there's no way to override this apart from patching.
module ActiveRecord
  class LogSubscriber < ActiveSupport::LogSubscriber
    def sql(event)
      self.class.runtime += event.duration
      return unless logger.info?

      payload = event.payload

      return if IGNORE_PAYLOAD_NAMES.include?(payload[:name])

      name  = "#{payload[:name]} (#{event.duration.round(1)}ms)"
      sql   = payload[:sql]
      binds = nil

      unless (payload[:binds] || []).empty?
        casted_params = type_casted_binds(payload[:type_casted_binds])
        binds = "  " + payload[:binds].zip(casted_params).map { |attr, value|
          render_bind(attr, value)
        }.inspect
      end

      name = colorize_payload_name(name, payload[:name])
      sql  = color(sql, sql_color(sql), true)

      info "  #{name}  #{sql}#{binds}"
    end

    private

    # AR Log Subscriber logs queries in debug mode by default
    # the class overrides debug method to add the query trace behaviour
    # however, our patch above logs the query in info mode by default
    # hence, we need to patch/override the info method with the same behaviour as well
    # `verbose_query_logs` is enabled only in non-production envs
    def info(progname = nil, &block)
      return unless super

      if ActiveRecord.verbose_query_logs
        log_query_source
      end
    end
  end

  # When error is not having messages, this block itself raises another error while trying to access messages
  # So to avoid raising the error here, added a check to ensure the messages is exist before accessing it and its keys
  module AutosaveAssociation
    private def _ensure_no_duplicate_errors
      if errors && errors.respond_to?(:messages) && errors.messages.is_a?(Hash)
        errors.messages.each_key do |attribute|
          errors[attribute]&.uniq!
        end
      end
    end
  end
end

module ActiveRecordBaseConnectionExtensions
  def execute(*query)
    query = query.size > 1 ? ActiveRecord::Base.send(:sanitize_sql_array, query) : query.first
    ActiveRecord::Base.connection.execute query
  end
end
ActiveRecord::Base.send(:extend, ActiveRecordBaseConnectionExtensions)


class ActiveRecord::Associations::AssociationScope
  private

    ACCOUNT_ID = "account_id".freeze

    def next_chain_scope(scope, reflection, next_reflection)
      key = reflection.join_primary_key
      foreign_key = reflection.join_foreign_key
      table = reflection.aliased_table
      foreign_table = next_reflection.aliased_table
      constraint = table[key].eq(foreign_table[foreign_key])

      if has_account_column?(table, foreign_table, scope)
        constraint = constraint.and(table[ACCOUNT_ID].eq(foreign_table[ACCOUNT_ID]))
      end

      if reflection.type
        value = transform_value(next_reflection.klass.polymorphic_name)
        scope = apply_scope(scope, table, reflection.type, value)
      end

      scope.joins!(join(foreign_table, constraint))
    end

    def has_account_column?(table, foreign_table, scope)
      column_for(table.table_name, ACCOUNT_ID,  scope) &&
        column_for(foreign_table.table_name, ACCOUNT_ID,  scope)
    end

    def column_for(table_name, column_name, scope)
      columns = scope.connection.schema_cache.columns_hash(table_name)
      columns[column_name]
    end
end


module ActiveRecord
  module Persistence
    module ClassMethods
      def _substitute_values(values)
        values.map do |name, value|
          attr = arel_table[name]
          bind = value.is_a?(Arel::Nodes::NamedFunction) ? value : predicate_builder.build_bind_attribute(attr.name, value)
          [attr, bind]
        end
      end
    end

    ACCOUNT_ID = "account_id".freeze

    def touch(*names, time: nil)
      unless persisted?
        raise ActiveRecordError, <<-MSG.squish
          cannot touch on a new or destroyed record object. Consider using
          persisted?, new_record?, or destroyed? before touching
        MSG
      end

      attribute_names = timestamp_attributes_for_update_in_model
      attribute_names |= names.map(&:to_s)

      unless attribute_names.empty?
        affected_rows = _touch_row(attribute_names, time)
        @_trigger_update_callback = affected_rows == 1
      else
        true
      end
    end


    def update_columns(attributes)
      raise ActiveRecordError, "cannot update a new record" if new_record?
      raise ActiveRecordError, "cannot update a destroyed record" if destroyed?
      _raise_readonly_record_error if readonly?

      attributes = attributes.transform_keys do |key|
        name = key.to_s
        name = self.class.attribute_aliases[name] || name
        verify_readonly_attribute(name) || name
      end

      update_constraints = _query_constraints_hash
      attributes = attributes.each_with_object({}) do |(k, v), h|
        h[k] = @attributes.write_cast_value(k, v)
        clear_attribute_change(k)
      end

      if has_account_id_column?
        affected_rows = self.class._update_record(
          attributes,
          update_constraints.merge({ "account_id": account_id })
        )
      else
        affected_rows = self.class._update_record(
          attributes,
          update_constraints
        )
      end
      affected_rows == 1
    end

    def destroy
      _raise_readonly_record_error if readonly?
      destroy_associations
      self.class.connection.add_transaction_record(self)
      @_trigger_destroy_callback = if persisted?
        destroy_row > 0
      else
        true
      end
      @destroyed = true
      freeze
    end

    private
      def has_account_id_column?
        self.class.column_names.include? ACCOUNT_ID
      end

      def _touch_row(attribute_names, time)
        time ||= current_time_from_proper_timezone

        attribute_names.each do |attr_name|
          write_attribute(attr_name, time)
          clear_attribute_change(attr_name)
        end

        _update_row(attribute_names, "touch")
      end

      def _update_row(attribute_names, attempted_action = "update")
        constraints = { self.class.primary_key => id_in_database }
        constraints['account_id'] = account_id if has_account_id_column?
        self.class._update_record(
          _patch_json_attributes(attributes_with_values(attribute_names)),
          constraints
        )
      end

    def _patch_json_attributes(values)
      json_columns = self.class.respond_to?(:json_patch_columns) ? self.class.json_patch_columns : []
      json_columns.each do |json_column|
        patch_json_column!(values, json_column.to_s)
      end
      values
    end

    # Handles JSON patching for a specific column
    def patch_json_column!(values, column)
      return unless values.key?(column) # Skip if the column is not being updated

      # Fetch old and new values from changes
      old_value, new_value = changes[column] || [{}, values[column]]

      # Compute the diff
      diff = calculate_json_diff(old_value || {}, new_value || {})

      if diff.present?
        # Use JSON_MERGE_PATCH for this column
        named_function = Arel::Nodes::NamedFunction.new(
          'JSON_MERGE_PATCH',
          [self.class.arel_table[column], Arel::Nodes::build_quoted(diff.to_json)]
        )
        # Replace the column value with a JSON_MERGE_PATCH SQL expression
        values[column] = named_function
      else
        # Remove the column from attributes if no changes
        values.delete(column)
      end
      values
    end

    # Calculate the difference between original and new JSON values
    def calculate_json_diff(original_value, new_value)
      diff = {}

      # Handle nil original value (new keys)
      if original_value.nil?
        new_value.to_h.each { |key, value| diff[key] = value unless value.nil? }
        return diff
      end

      # Handle updates and additions
      new_value.to_h.each do |key, value|
        diff[key] = value if original_value[key.to_s] != value
      end

      # Handle removals (keys present in original but missing in new)
      original_value.to_h.each do |key, _|
        diff[key] = nil unless new_value.key?(key)
      end

      diff
    end

      def destroy_row
        _delete_row
      end

      def _delete_row
        if has_account_id_column?
          self.class._delete_record({self.class.primary_key => id_in_database, "account_id": account_id})
        else
          self.class._delete_record(self.class.primary_key => id_in_database)
        end
      end
  end
end

module ActiveRecordOverrides

  def committed!(should_run_callbacks: true)
    super(should_run_callbacks: should_run_callbacks)
  rescue => e
    logger.error e.message + "\n " + e.backtrace.join("\n ")
    raise
  end
  RESPOND_TO_OVERRIDES = [:to_ary, :to_a, :empty?, :marshal_dump, :_dump, :strftime].freeze
  private
  def respond_to_overrides(attribute)
    # Array.flatten calls respond_to?(:to_ary) for each object.
    # Rails calls array's flatten method on query result's array object. This was added to fix that.
    # model.present? or model.blank? checks if model responds to :empty?
    # if false is returned for object.respond_to?(:empty?)
    # object.blank? is evaluated as : !self
    # [GENERAL] : Revisit this later
    # DateTimeFormatter class from blueprint gem calls respond_to?(:strftime), when association been used in blueprints.
    RESPOND_TO_OVERRIDES.include?(attribute.to_sym)
  end
end
ActiveRecord::Base.send(:include, ActiveRecordOverrides)

# When scope has distinct query, running count query for pagination is erroring out with duplicate column
# It is already handled when distinct is set to nil, and in Rails 4 it is being set to nil based on columns in select query (pattern to match DISTINCT)
# Adding the same here, to avoid raising error in count query
module ActiveRecord
  module Calculations
    private
      def perform_calculation(operation, column_name)
        operation = operation.to_s.downcase

        # If #count is used with #distinct (i.e. `relation.distinct.count`) it is
        # considered distinct.
        distinct = distinct_value

        if operation == "count"
          column_name ||= select_for_count
          if column_name == :all
            if !distinct
              distinct = distinct_select?(select_for_count) if group_values.empty?
            elsif group_values.any? || select_values.empty? && order_values.empty?
              column_name = primary_key
            end
          end
          distinct = nil if distinct_select?(select_for_count)
        end

        if group_values.any?
          execute_grouped_calculation(operation, column_name, distinct)
        else
          execute_simple_calculation(operation, column_name, distinct)
        end
      end
  end
end

module ActiveRecordTransactionOverrides
  def commit_records
    ite = records&.uniq || []
    while record = ite.shift
      if @run_commit_callbacks
        begin
          record.committed!
        rescue => e
          record.logger.error(e) if record.respond_to?(:logger) && record.logger
        end
      else
        # if not running callbacks, only adds the record to the parent transaction
        record.add_to_transaction
      end
    end
  ensure
    ite.each { |i| i.committed!(should_run_callbacks: false) }
  end
end

# Since Transaction class is not part of auto load list, invoking NullTransaction which is part of auto load to initialize all classes in the module
# TODO_RAILS5, check overriding in on_load
ActiveRecord::ConnectionAdapters::NullTransaction
ActiveRecord::ConnectionAdapters::Transaction.prepend(ActiveRecordTransactionOverrides)

# In Rails 3. submit button we are not getting id.This method is for QA Automation
module ActionView
  module Helpers
    class FormBuilder
      def submit(value=nil, options={})
        value, options = nil, value if value.is_a?(Hash)
        value ||= submit_default_value
        @template.submit_tag(value, options.reverse_merge(:id => "#{object_name}_submit"))
      end
    end
  end
end

ActiveModel::Errors.class_eval do
  def fd_json(options=nil)
    a = []
    to_hash.map do |key, values|
      values.each do |val|
        a << [key.to_s, val]
      end
    end
    a.to_json
  end

  def to_xml(options = {})
    to_a.to_xml({ root: 'errors', skip_types: true }.merge!(options))
  end
end

if Rails.env.development?
  module BetterErrors
    class ErrorPage
      def exception_message
        exception.message&.strip&.gsub(/(\r?\n\s*\r?\n)+/, "\n")
      end
    end
  end
end

# patch for uri issue -
# https://stackoverflow.com/questions/9469825/why-uri-escape-fails-when-called-on-actionviewoutputbuffer
# to be checked when upgrading chargebee / ruby/rails version
module ChargeBee
  module Util

    def self.as_str(value)
      if value.is_a?(ActiveSupport::SafeBuffer)
        return value.to_str
      else
        return value.to_s
      end
    end

  end
end

# Post rollout - https://freshworks.freshrelease.com/ws/FS/tasks/FS-111625
class String
  def parameterize(separator = "-", preserve_case = false)
    if separator.is_a?(Hash)
      ActiveSupport::Inflector.parameterize(self, **separator)
    else
      ActiveSupport::Inflector.parameterize(self, separator: separator, preserve_case: preserve_case)
    end
  end
end

module ActiveSupport
  class TimeWithZone

    def to_yaml(options = {})
      utc.to_yaml(options)
    end
  end
end

# to_liquid wont work on Collection, need to convert the collection to an array before calling to_liquid
# to handle for all poral drops, added as a patch
module ActiveRecord
  class Relation
    def method_missing(name, *args, &block)
      return super unless name == :to_liquid

      to_a.to_liquid
    end

    def respond_to_missing?(name, include_private = false)
      name == :to_liquid || super
    end
  end
end

# In Rails 5, Performed? is checking committed? on response without checking response existence
module ActionController
  class Metal < AbstractController::Base
    def performed?
      response_body || (response && response.committed?)
    end
  end
end

module ActiveModel
  module AttributeAssignment
    private
      def _assign_attributes(attributes)
        attributes = attributes.to_h.with_indifferent_access if attributes.is_a?(ActionController::Parameters)
        attributes.each do |k, v|
          _assign_attribute(k, v)
        end
      end

      def _assign_attribute(k, v)
        v = v.to_h.with_indifferent_access if v.is_a?(ActionController::Parameters)
        public_send("#{k}=", v)
      rescue NoMethodError, NameError
        if respond_to?("#{k}=")
          raise
        else
          raise UnknownAttributeError.new(self, k)
        end
      end
  end

  class AttributeSet
    def write_from_user(name, value)
      value = value.to_h.with_indifferent_access if value.is_a?(ActionController::Parameters)
      attributes[name] = self[name].with_value_from_user(value)
    end
  end
end

class ActionController::Parameters
  def yaml_initialize( tag, val )
    if tag == "tag:yaml.org,2002:map:ActionController::Parameters"
      @parameters = val.to_h.with_indifferent_access
      @permitted = true
    elsif tag == "tag:ruby.yaml.org,2002:object:ActionController::Parameters"
      @parameters = val['parameters'].to_h.with_indifferent_access
      @permitted = val['permitted']
    end
  end

  def count
    to_h.count
  end

  def size
    to_h.size
  end

  def symbolize_keys
    to_h.symbolize_keys
  end

  def deep_symbolize_keys
    to_h.deep_symbolize_keys
  end

  def to_h
    Rails.logger.debug("Converting unpermitted params to hash") unless permitted?
    convert_parameters_to_hashes(@parameters, :to_h)
  end

  def first
    to_h.first
  end

  def to_a
    to_h.to_a
  end

  def with_indifferent_access
    to_h.with_indifferent_access
  end

end

# Faraday gem is not supporting no proxy in current version. It supports in 0.13 as per documentation
# but upgrading gem didn't work still. 0.14 onwards, it supports overriding proxy, if we upgrade faraday
# to above this version, we can remove below patch and check if no proxy works. Currently upgrading
# faraday above 0.13 presents too many external gem dependencies which increases scope considerably
# and increases impact in app. So we can do that later when needed. Lego / email service / freshcaller
# calls are currently going to a private endpoint, but faraday sends it via edge egress and doesn't follow
# no proxy so edge can't reach lego via edge's NAT and requests fail, so adding below patch to implement
# faraday following no proxy. In some cases req.path has the domain and in some cases, url_prefix has the
# domain, so checking for the domain presence from no_proxy list in either for skipping proxy.
module Faraday
  class Connection
    def build_request(method)
      Request.create(method) do |req|
        req.params  = self.params.dup
        req.headers = self.headers.dup
        req.options = self.options.merge(:proxy => self.proxy)
        yield(req) if block_given?
        req.options.delete(:proxy) if req.options[:proxy] && ENV["no_proxy"] && ENV["no_proxy"].split(",").any? do |domain|
          (req.path && req.path.include?(domain)) || (self.url_prefix.to_s.include?(domain))
        end
      end
    end
  end

  # MissingDependency error was deprecated in faraday gem but is still returned from SearchService.
  # Patched this Error for search service compatibility.
  class MissingDependency < Error; end
end

# HTTParty gem also does not support http_proxy in some cases which we are currently using
# It completely does not support no proxy. So we are putting below module which has proxy
# inclusion logic along with no proxy implementation and mixin prepending into HTTParty
# request implementation which calls super for further processing. We are not patching
# the method, instead including logic for proxy and prepending to original super implementation
# so for future changes also this is going to work without further management.
module HTTParty
  module RequestWithProxy

    def initialize(http_method, path, o={})
      o.merge!({
        http_proxyaddr: EDGE_EGRESS_CONFIG[:proxy_addr],
        http_proxyport: EDGE_EGRESS_CONFIG[:proxy_port],
        http_proxyuser: EDGE_EGRESS_CONFIG[:proxy_user],
        http_proxypass: "X"
      }) if add_proxy?(path)
      super(http_method, path, o)
    end

    def add_proxy?(path)
      ($redis_others.get("edge_egress_enabled").to_bool rescue false) && ENV["no_proxy"] && !(ENV["no_proxy"].split(",").any? do |domain|
        URI(path) && URI(path).host && URI(path).host.include?(domain)
      end)
    end
  end

  class Request
    prepend RequestWithProxy
  end
end

module ActiveRecordShards
  module SchemaDumperExtension
    def dump(stream)
      stream = super(stream)
    end
  end
end

# Patching this LHM method to skip tables with 0 rows.
module Lhm
  class Chunker
    private

    def execute_batch_mode
      return if @start.nil? # Only hanlded this case. Remaing comes from the Lhm gem method
      start_value = @start - 1
      loop do
        next_primary_key_value = @connection.select_last(select_query(start_value, origin_primary_key)).to_h["#{origin_primary_key}"]
        affected_rows = @connection.update(copy_batchwise(select_query(start_value)))

        if affected_rows > 0
          sleep(throttle_seconds)
        elsif next_primary_key_value.nil? || next_primary_key_value >= @limit
          break
        end

        start_value = next_primary_key_value
        print '.'
      end
      print "\n"
    end
  end
end

Rails.backtrace_cleaner.add_silencer { |line| line =~ /rails6_patches/ }
Rails.backtrace_cleaner.add_silencer { |line| line =~ /application_concern.rb/ }
Rails.backtrace_cleaner.add_silencer { |line| line =~ /around_replica_extension.rb/ }
