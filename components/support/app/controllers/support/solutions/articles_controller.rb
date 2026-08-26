class Support::Solutions::ArticlesController < SupportController 
  
  include Ticket::TicketActions
  include Solution::Feedback
  include Helpdesk::Permission::Ticket
  include Support::V2::ResponseRenderer

  before_action :handle_freddy_trace_id, only: [:show]
  before_action :load_and_check_permission, except: :index

  before_action :render_404, unless: :article_visible?, only: :show

  before_action :load_agent_actions, only: :show

  before_action { |c| c.check_portal_scope :open_solutions }

  rescue_from ::AbstractController::ActionNotFound, :with => :handle_unknown

  before_action :load_vote, only: [:thumbs_up]

  skip_before_action :verify_authenticity_token, only: [:thumbs_up, :thumbs_down]
  before_action :verify_authenticity_token, only: [:thumbs_down, :thumbs_up, :create_ticket], if: -> { logged_in? && !is_native_mobile? }

  before_action :generate_ticket_params, :check_permissibility, :whitelist_ticket_params, only: [:create_ticket]
  after_action :add_watcher, :add_to_article_ticket, only: :create_ticket, if: :no_error
  before_action :is_from_ml?, only: [:show, :thumbs_up, :thumbs_down, :feedback_form, :create_ticket]
  before_action :build_ticket, only: [:create_ticket]

  def handle_unknown
     redirect_to send(Helpdesk::ACCESS_DENIED_ROUTE)
  end
  
  def index
    redirect_to support_solutions_path
  end
  
  def show
    is_accessible_in_portal = main_portal? unless ::Account.current.multiple_portals_itsm_enabled?
    is_accessible_in_portal ||= current_portal.has_solution_category?(@article.folder.category_id)
    wrong_portal and return unless is_accessible_in_portal
    respond_to do |format|
      format.html { 
        load_page_meta
        set_portal_page :article_view 
      }
      format.json do
        render json: Solution::ArticleBlueprint.render_as_json(@article, view: :support_show)
      end
    end
  end

  def thumbs_up
    update_votes(:thumbs_up, 1)
    return render_response if current_account.support_v2_enabled? && !@current_ml_ticket
    if @current_ml_ticket && @current_ml_ticket.status != ::Ticket::TicketField::TicketStatus::CLOSED
      if is_requester?
        @current_ml_ticket.update(status:CLOSED)
        render body: I18n.t('ml.feedback.thumbs_up_res', ticket_id: @current_ml_ticket.display_id).html_safe
      else
        render body: I18n.t('solution.articles.article_useful').html_safe
      end
      update_ml_votes(:thumbs_up, 1)
    else
      render body: I18n.t('solution.articles.article_useful').html_safe
    end
  end

  def thumbs_down
    load_vote
    # Voting down the article
    update_votes(:thumbs_down, 0)
    update_ml_votes(:thumbs_down, 0) if @current_ml_ticket
  end

  def feedback_form
    return render_response if current_account.support_v2_enabled? && !@current_ml_ticket
    # Getting a new object for submitting the feeback for the article
    @ticket = Helpdesk::Ticket.new
    respond_to do |format|
      format.xml{ head :ok }
      format.json { head :ok }
      format.html{
        render :partial => "feedback_form", :locals => { jwt: params[:jwt] || false }
      }
    end
  end

  def hit
    @article.increment_count(:hits)
    render_tracker
  end

  def create_ticket
    # Message to the user based on success of ticket submission
    check_feedback = create_the_ticket(nil, true)
    @article.increment_count(:feedback, params.slice(:helpdesk_ticket_description, :message))
    thumbs_down
    return render_response(status: check_feedback ? :ok : :unprocessable_entity) if current_account.support_v2_enabled?
    check_feedback ? render(plain: I18n.t('solution.articles.article_not_useful')) : feedback_error
  end

  def feedback_error
    render :partial => "feedback_form", :locals => { jwt: params[:jwt] || false }
  end


  private

    def handle_freddy_trace_id
      return unless params[:trace_id]
      ServiceBot::Freddy::Feedback.new(trace_id: params[:trace_id], property: "solutions_read_more_clicked:#{params[:id]}", params: params).call
    end

    def check_permissibility
      if(params[:helpdesk_ticket].present? && params[:helpdesk_ticket][:email].present?)
        unless can_create_ticket? params[:helpdesk_ticket][:email]
          current_account.support_v2_enabled? ? render_response : render(plain: I18n.t('solution.articles.article_not_useful'))
          return false
        end
      end
    end

    def load_and_check_permission
      @article = current_account.solution_articles.includes(:folder).find(params[:id])
      unless @article && @article.folder.visible?(current_user)    
        unless logged_in?
          session[:return_to] = "/a/solutions/articles/#{@article.id}"
          redirect_to login_url
        else
          flash[:warning] = t(:'flash.general.access_denied')
          redirect_to support_solutions_path and return
        end
      end
    end

    def article_visible?
      (current_user && current_user.agent? && privilege?(:view_solutions)) || @article.published?
    end

    def load_agent_actions
      @agent_actions = []
      @agent_actions <<   { url: "/a/solutions/articles/#{@article.id}/edit",
                            label: t('portal.preview.edit_article'),
                            icon: "edit" } if privilege?(:manage_solutions)
      @agent_actions <<   { url: "/a/solutions/articles/#{@article.id}",
                            label: t('portal.preview.view_on_helpdesk'),
                            icon: "preview" } if privilege?(:view_solutions)
      @agent_actions
    end
    
    def load_page_meta
      @page_meta ||= {
        :title => @article.title,
        :description => @article.description,
        :canonical => support_solutions_article_url(@article, :host => current_portal.host)
      }
    end

    def no_error
      @ticket.present? && !@ticket.errors.any?
    end

    def update_votes(incr, vote)
      @article.increment_count(incr) and return unless current_user

      @vote.vote = vote
      if @vote.new_record?
        @article.increment_count(incr)
      elsif @vote.vote_changed?
        @article.send("toggle_#{incr}!")
      end
      @vote.save
    end

    def update_ml_votes(incr, vote)
      @jwt_hash[:article].each  do |article|
        article.deep_symbolize_keys!
        article[:text] = article[:title]
        article[:articleId] = article[:id]

        if article[:id] == @article.id
          if incr.to_s == 'thumbs_up'
            article[:useful] = "true"
          else
            article[:useful] = "false"
          end 
        else
          article[:useful] = ' '   
        end
        article.delete(:id)
        article.delete(:title)
        article.delete(:desc_un_html)
      end
      
      query = "#{@current_ml_ticket.subject} #{@current_ml_ticket.description}"
      
      portal_id = @current_ml_ticket.portal.id
      ml_params = { queryId: @current_ml_ticket.id,query: query, queryDate: (Time.now.utc.to_f * 1000.0).to_i, faqs: @jwt_hash[:article].to_a, portal_id: portal_id}
      
    end

    def load_vote
      @vote = @article.votes.find_or_initialize_by(user_id: current_user.id) if current_user
    end

    def redirect_url
      support_solutions_path
    end
    
    def is_from_ml?
      return false unless params[:jwt]
      @jwt_hash = decode_jwt_token
      ml_params = @jwt_hash && @jwt_hash[:consumer].eql?(ArticleTicket::SUPPORTED_TYPES[:ml])
      
      
      #  Commented  Reason => Initially if an attempt to see ml suggestion without login case , 
      #routed to login page but there could be possiblity that major proportion of users would try without login
      
      # if ml_params  && !logged_in?  
      #   redirect_to login_url
      # else
      #   ml_add_to_article_ticket 
      # end
      
      if ml_params
        query = Solution::Article.where(:id => @jwt_hash[:articles]).select(:id,:title, :desc_un_html).to_sql
        articles = ActiveRecord::Base.connection.select_all(query)
        @jwt_hash[:article] = articles
        
        ml_add_to_article_ticket 
        @current_ml_ticket = ticket_info @jwt_hash[:ticket_id] 
      end
      #@sas_ticket = current_account.tickets.unresolved.find_by_display_id(@jwt_hash[:ticket_id]) 
      ml_params
    end

    def decode_jwt_token
      # added to skip unpredicted ascii chars if anything appended
      begin
        jwt_hash ||= JWT.decode(params[:jwt].gsub(/(\n|\t|\r|\s|\\)/, "") , Helpdesk::SECRET_2)[0].symbolize_keys
      rescue JWT::VerificationError
        jwt_hash ||= JWT.decode(params[:jwt].gsub(/(\n|\t|\r|\s|\\)/, "") , Helpdesk::OLD_SECRET_2)[0].symbolize_keys
        Rails.logger.info("[OLD_SECRET_USED] Old Secret used for JWT decode in articles")
      rescue
        jwt_hash ||= nil
      end
      jwt_hash
    end

    def is_requester?
      current_user && @current_ml_ticket.requester_id == current_user.id
    end

    def ml_add_to_article_ticket
      #@jwt_hash[:ticket_id]
      @current_ticket = ticket_info @jwt_hash[:ticket_id]
      ml_article_ticket_entries = ArticleTicket.mapping_type(ArticleTicket::SUPPORTED_TYPES[:ml]).where("ticket_id = ? and article_id = ? and account_id = ?",@current_ticket.id, @article.id, current_account.id).first
      unless ml_article_ticket_entries
        article_ticket =  ArticleTicket.new(article_id: @article.id, ticket_id: @current_ticket.id)
        article_ticket.mapping_type = ArticleTicket::SUPPORTED_TYPES[:ml]
        article_ticket.account_id = current_account.id
        article_ticket.save
      end
    end

    def ticket_info display_id
      current_account.tickets.find_by(display_id: @jwt_hash[:ticket_id])
    end
end
