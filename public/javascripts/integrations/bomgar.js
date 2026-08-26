var BomgarWidget = ProtoClass.create();
BomgarWidget.prototype= {

	BomgarConsole : new Template(
		'<div class="remote_support">Click on the button below to start a session with the requester. Session details will be added to the ticket.'+
		'<div class="pin_submit"><input type="submit" id="bomgarKeygenButton" class="btn" value="New Bomgar Session" onclick="bomgarWidget.generateSessionKey();return false;" /></div>' +
		'</div></div>'
	),


	BomgarSessionInstructions : new Template(
		'<hr /><b>Remote Session Instructions</b><br />'+
		'Pincode : <b>#{shortCode}</b><br/>'+
		'Click the link below to start your remote session<br/>'+
		'<a href=\"#{bomgarSessionUrl}\" target="_blank"> Bomgar Session URL </a><br /><br />'+
		'Or go to the url given below and enter the shortcode <b>#{shortCode}</b> in the session key box to start your session<br/><br/>'+
		'<a href =\"http://#{bomgarPageUrl}\" target="_blank">#{bomgarPageUrl}</a>'+
		'<hr/><br/>'
	),

	initialize:function(bomgarBundle){
		jQuery("#bomgar_widget").addClass('loading-fb');
		bomgarWidget = this;
		this.bomgarBundle = bomgarBundle;
		this.freshdeskWidget = new Freshdesk.Widget({
			//application_id:logmeinBundle.application_id,
			anchor:"bomgar_widget",
			app_name:"bomgar",
			use_server_password: true,
			ssl_enabled:"true",
			domain:bomgarBundle.bomgar_url
		})

		if(jQuery("#ReplyButton").length == 0) {
			this.freshdeskWidget.alert_failure("Could not add reply to the ticket.")
		}
		else{
			this.getLoggedInRepresentatives();
		}
		

	},

	renderBomgarConsole:function() {
		this.freshdeskWidget.options.application_html=function(){
			return bomgarWidget.BomgarConsole.evaluate({});
		}
		this.freshdeskWidget.display();
	},

	getLoggedInRepresentatives:function() {
		generateLoggedInRepEndpoint = "/api/command?username=#{username}&password={{password}}&action=get_logged_in_reps";
		this.freshdeskWidget.request({
				rest_url: generateLoggedInRepEndpoint.fs_interpolate({
					username: bomgarBundle.username
				}) ,
				on_failure: this.processFailure,
				on_success: this.loggedInRepSuccess.bind(this)
		});
	},

	loggedInRepSuccess:function(response) {
		if (response.status == 200) {
			var responseJson = response.responseJSON;
			jQuery("#bomgar_widget").removeClass('loading-fb');
			if (responseJson.logged_in_reps != undefined) {
				this.renderBomgarConsole();
			} else {
				if (responseJson.hasOwnProperty("error")) {
					bomgarWidget.handleError(responseJson)
				} 
				else {
					bomgarWidget.freshdeskWidget.alert_failure("There are no representatives at current time. Please try after sometime.")
				}
			}
		};
	},

	generateSessionKey:function() {
		jQuery('#bomgarKeygenButton').prop('value', 'Generating Session Key...');
		jQuery('#bomgarKeygenButton').attr('disabled', 'disabled');
		generateSessionEndpoint = "/api/command?username=#{username}&password={{password}}&action=generate_session_key&type=support&queue_id=general&session.custom.external_key=#{ticketId}&session.custom.agent_id=#{agentId}";
		this.freshdeskWidget.request({
				rest_url: generateSessionEndpoint.fs_interpolate({
					username: bomgarBundle.username,
					ticketId: bomgarBundle.ticketId,
					agentId: bomgarBundle.agentId
				}) ,
				on_failure: this.processFailure,
				on_success: this.processSessionKeySuccess.bind(this)
		});	
	},

	processSessionKeySuccess:function(response) {
		
		if(response.status == 200){
			var responseJson = jQuery.parseJSON(response.responseText);
			jQuery('#bomgarKeygenButton').prop('value', 'New Bomgar Session');
			jQuery('#bomgarKeygenButton').removeAttr('disabled');

			if (responseJson.hasOwnProperty("error")) {
				bomgarWidget.handleError(responseJson)
			} else{
				jQuery('#ReplyButton').trigger("click");
				insertIntoConversation(bomgarWidget.BomgarSessionInstructions.evaluate({ bomgarSessionUrl: responseJson.session_key.key_url,shortCode: responseJson.session_key.short_key,bomgarPageUrl: bomgarBundle.bomgar_url}), 'cnt-reply-body');
			}

		}

	},
	handleError:function(responseJson) {
		var errorMsg;
		if (responseJson.error == "Login failed") {
			errorMsg = "Bomgar login failed. Please verify your username and password in integration settings."
		} else{
			errorMsg = responseJson.error
		}

		bomgarWidget.freshdeskWidget.alert_failure(errorMsg)
	}

}
bomgarWidget = new BomgarWidget(bomgarBundle);