class Admin::GamificationController < Admin::AdminController
  
  before_action { |c| c.requires_feature :gamification }
  before_action :validate_workspace

  def index
    @scoreboard_ratings = Workspace.current.scoreboard_ratings
    @scoreboard_levels = Workspace.current.scoreboard_levels.order("points ASC")
    @quests = all_scoper.all
  end
  
  def toggle
    if feature?(:gamification_enable)
      Dashboard::Features::WidgetDeletionMethods.new(:gamification_enable).enqueue_to_make_inactive if current_account.custom_dashboard_enabled?
      current_account.features.gamification_enable.destroy
    else
      current_account.features.gamification_enable.create
    end
    current_account.reload

    render json: { is_enabled: feature?(:gamification_enable) }.to_json, status: :ok
  end

  def update_game    
    params[:scoreboard_ratings].each do |_key, sb|
      scoreboard_rating = Workspace.current.scoreboard_ratings.find(sb[:id])
      unless scoreboard_rating.update_attribute(:score, sb[:score])
        flash[:error] = t(:'admin.gamification.error_updated')
        redirect_back(fallback_location: root_path) and return
      end
    end

    params[:scoreboard_levels].each do |_key, sl|
      scoreboard_level = Workspace.current.scoreboard_levels.find(sl[:id])
      unless scoreboard_level.update_attribute(:points, sl[:points])
        flash[:error] = t(:'admin.gamification.error_updated') #error?!
        redirect_back(fallback_location: root_path) and return
      end
    end

    flash[:notice] = t(:'admin.gamification.successfully_updated')
    redirect_back_or_default redirect_gamification
  end

  protected

  def scoper
    Workspace.current.quests
  end

  def all_scoper
    Workspace.current.all_quests
  end

  private

  def allowed_to_access?
    return super if !(action.eql?(:toggle)) || Workspace.single_workspace_mode
    current_user.privilege?(:configure_gamification, nil, options: { account_level_access: true })
  end

  def redirect_gamification
    "/ws/#{Workspace.current.try(:display_id)}/admin/gamification"
  end

  def validate_workspace
    access_denied if Workspace.current.global_workspace? && %i(toggle index).exclude?(action)
  end
end