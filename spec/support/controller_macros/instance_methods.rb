# frozen_string_literal: true
module ControllerMacros
  module InstanceMethods
    %w[get post put patch delete options head].each do |method|
      define_method method do |*args|
        Bullet.profile do
          super *args
        end
      end
    end
  end
end
