# frozen_string_literal: true
class OffboardingRequestDrop < BaseDrop
  def initialize(source)
    super source
  end

  def before_method(method)
    if (actor_id = method.gsub('actor_', '').to_i) != 0
      actor_hash(actor_id)
    else
      super
    end
  end

  def actor_hash(actor_id)
    @source.placeholders_hash(actor_id)
  end
end
