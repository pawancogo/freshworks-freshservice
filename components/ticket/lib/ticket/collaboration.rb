class Ticket::Collaboration
  # include Collaboration::TicketFilter

  HK_CLIENT_ID = "fsv"
  TOKEN_EXPIRY_TIME = 7200 # (in sec) 2 HRS
  DEF_PAGE_NUM = 1
  DEF_FETCH_LIMIT = 30
  FILTER_LIST = ["ongoing_collab"]
  ONGOING_COLLAB_ROUTE = "helpkit/users.ongoingcollab.get" # Todo (Mayank): move this to collab.yml
  GET_COLLAB_COUNT_ROUTE = "helpkit/users.ongoingcollab.getcount" # Todo (Mayank): move this to collab.yml

  def initialize(ticket_id=nil)
    @ticket = Account.current.tickets.find_by(display_id: ticket_id) if ticket_id
  end
  
  def access_token(for_user = nil, group_id = nil)
    token_data = {
      :ticketId => @ticket.display_id.to_s, 
      :userId => for_user || User.current.id.to_s, 
      :accountId => Account.current.id.to_s
    }
    token_data.merge!({:groupId => group_id}) if group_id.present?
    JWT.encode(token_data, Account.current.collab_settings.key)
  end

  def valid_token?(jwt_token)
    if jwt_token.present?
      parse_payload(jwt_token)
          decode_claim(jwt_token)
          valid_claims? && valid_group_claim?
    else
      false
    end
  end

  def convo_token(ticket_id)
    JWT.encode({
      :ConvoId => ticket_id.to_s, 
      :UserId => User.current.id.to_s, 
      :exp => (Time.now.to_i + TOKEN_EXPIRY_TIME)
  }, Account.current.collab_settings.key)
  end

  def acc_auth_token
    generate_acc_auth_token
  end

  def ticket_payload
    {
    :display_id => @ticket.display_id.to_s,
    :is_closed => @ticket.spam == true || @ticket.deleted == true,
    :responder_id => @ticket.responder_id.to_s,
    :convo_token => Ticket::Collaboration.new.convo_token(@ticket.display_id),
    :subject => @ticket.subject.html_safe,
    :account_suspended => Account.current.subscription.suspended?
    }.to_json if @ticket.present?
  end

  def account_payload
    {
      :client_id => HK_CLIENT_ID,
      :client_account_id => Account.current.id.to_s,
      :init_auth_token => acc_auth_token,
      :collab_url => CollabConfig['collab_url'],
      :rts_url => CollabConfig['rts_url'],
      :user => {
        :uid => User.current.id.to_s,
        :name => User.current.name.html_safe,
        :email => User.current.email.html_safe,
      }
    }.to_json
  end

  def update_agent_for_convo(params)
    auth_token = JWT.encode({
      "ClientId" => HK_CLIENT_ID,
      "IsServer" => "1",
      "ClientAccountId" => Account.current.id.to_s,

    },CollabConfig['secret_key'])

    begin
    #conversation owner set
    res = RestClient::Request.execute({
        method: :post,
        url: "#{CollabConfig['collab_url']}/conversations.owner.set",
        headers: {
          'Authorization' => auth_token,
          'ClientId' => HK_CLIENT_ID,
          'Content-Type' => 'application/json'
        },
        payload: {
          "co_id" => params[:display_id].to_s,
          "co_name" => params[:subject],
          "uid" => params[:responder_id].to_s
        }.to_json
    })
      if res.code == 200
        Rails.logger.info("[Collaboration] Conversation #{params[:display_id]} updated 
          for owner AGENT_ID = #{params[:responder_id]}")
      end
    rescue => e
      Rails.logger.error("[Collaboration] Conversation owner update failed for TICKET_ID = #{params[:display_id]} 
        and  AGENT_ID = #{params[:responder_id]} with #{e.message}")
    end 
  end

  private
  
  def parse_payload(jwt_token)
      header_segment, payload_segment, claim_segment = jwt_token.split('.')
      begin
          @payload = JSON.parse(JWT.base64url_decode(payload_segment), :symbolize_names => true) 
      rescue JSON::ParserError 
          raise JWT::DecodeError, 'Invalid segment encoding' 
      end
    end

  def decode_claim(jwt_token)
    secret = Account.current.collab_settings.key
    begin
        @decoded_claim = JWT.decode(jwt_token, secret)[0].symbolize_keys
      rescue => jwt_error
          Rails.logger.info "Unable to decode jwt_token: #{jwt_token} secret: #{secret}. will ignore: #{jwt_error}"
      end
  end

  def valid_claims?
    @decoded_claim && 
      @decoded_claim[:accountId] == Account.current.id.to_s && 
      @decoded_claim[:ticketId] == @ticket.display_id.to_s && 
      @decoded_claim[:userId] == User.current.id.to_s
  end

  def valid_group_claim?
    # Group must be unavailable
    # if not, user must be member of group
    @decoded_claim[:groupId].blank? || User.current.group_member?(@decoded_claim[:groupId].to_i)
  end

  def get_remote(uri)
    begin
      # TODO (mayank): Check for ssl issues 
      res = RestClient::Request.execute(
        :method => :get, 
        :url => uri, 
        :headers => { 
          'Authorization' =>  generate_acc_auth_token(true),
          'ClientId' => HK_CLIENT_ID
      })
      Rails.logger.info "collab: res: #{res}."
    rescue  => e
      Rails.logger.error "collab: error: #{e}."
    end
    res
  end

  def generate_acc_auth_token(is_server=false)
    JWT.encode({
      :ClientId => HK_CLIENT_ID, 
      :ClientAccountId => Account.current.id.to_s, 
      :IsServer => (is_server ? "1" : "0"), 
      :UserId => User.current.id.to_s, 
      :exp => (Time.now.to_i + TOKEN_EXPIRY_TIME)
    }, Account.current.collab_settings.key)
  end

end
