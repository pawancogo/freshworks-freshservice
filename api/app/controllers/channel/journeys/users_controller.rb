# frozen_string_literal: true

module Channel
  module Journeys
    class UsersController < ApiApplicationController
      include Channel::Internal::InternalServicesConcern
      include Channel::Internal::FilterPreferencesConcern
      before_action :require_feature
      skip_before_action :build_object, only: [:create]

      def create
        return render_view(UserBlueprint, business_user, 200, {view: :journey_guest_user_details, root: :requester}) if business_user.present?
        user_create_sobj = UserCreateService.new({
                            user_params: { account_id: Account.current.id, name: extract_name_from_email(params[:email]), phone: ContactConstants::DEFAULT_PHONE_NUMBER,
                              user_role: User::USER_TYPE_CODE[:guest_user], preferences: { user_preferences: construct_jrny_guest_user_info }
                            }
                          })
        @user = user_create_sobj.call
        if @user
          render_view(UserBlueprint, @user, 201, {view: :journey_guest_user_details, root: :requester})
        else
          @item = user_create_sobj.user
          render_custom_errors
        end
      end

      def update
        user_update_sobj = UserUpdateService.new({
                            user_params: {
                              name: extract_name_from_email(params[:email]),
                              preferences: { user_preferences: {jrny_guest_user_info: {email: params[:email], journey_request_id: @item.jrny_guest_user_info[:journey_request_id]} } }
                            },
                            user_id: @item.id
                          })
        @user = user_update_sobj.call
        if @user
          render_view(UserBlueprint, @user, 200, {view: :journey_guest_user_details, root: :requester})
        else
          @item = user_update_sobj.user
          render_custom_errors
        end
      end

      def destroy
        @item.deactivate_contact!
        head(:no_content)
      end

      def forget
        @item.forget
        head(:no_content)
      end

      private

      def business_user
        current_account.user_emails.user_for_email(params[:email])
      end

      def extract_name_from_email(email)
        email.split('@').first
      end

      def construct_jrny_guest_user_info
        {
          jrny_guest_user_info: { email: params[:email], journey_request_id: params[:journey_request_id] }
        }
      end

      def scoper
        current_account.guest_users
      end

      def permitted_params
        params.require(:user).permit(:email, :journey_request_id)
      end

      def validate_params
        guest_user_validation = UserValidation.new(permitted_params, params[:action])
        render_custom_errors(guest_user_validation, true) unless guest_user_validation.valid?
      end

      def require_feature
        render_request_error(:require_feature, 403) unless Account.current.features_included?(:journeys)
      end
    end
  end
end
