window.gdrive = {
	authenticateWithGoogle: function (gdrive_id,gdrive_key,callback) {
		this.gdrive_id = gdrive_id;
		this.gdrive_key = gdrive_key;
		this.Options = callback;
		this.access_token;
		if(this.access_token === undefined){
			initGoogleAuthToken();
		}
		else{
			setupPicker();
		}
	}	
}
function initGoogleAuthToken(){
	let client =  window.google.accounts.oauth2.initTokenClient({
		client_id: this.gdrive_id,
		scope: 'https://www.googleapis.com/auth/drive',
		callback: this.initGoogleAuthTokenSuccess.bind(this)
	})
	client.requestAccessToken()
}

function initGoogleAuthTokenSuccess(response){
	this.handleAuthentication(response).bind(this);
	return;
}

function handleAuthentication(result) {
	if(result && result.access_token) {
		window.gdrive.access_token = result.access_token;
		setupPicker();
	}
	else if (result.error !== 'popup_closed_by_user') {
		alert(I18n.t('js_translations.integrations.google_drive.error'));
	}
	else if (result && !result.access_token && result.error){
		alert(I18n.t('js_translations.integrations.google_drive.error'));
	}
}
function setupPicker(){
	var picker = new google.picker.PickerBuilder()
	  .setOAuthToken(window.gdrive.access_token)
	  .setDeveloperKey(this.gdrive_key)
	  .addView(new google.picker.DocsUploadView())
	  .addView(new google.picker.View(google.picker.ViewId.RECENTLY_PICKED))
	  .addView(new google.picker.DocsView()
	  	.setIncludeFolders(true)
		.setOwnedByMe(true)
		.setSelectFolderEnabled(true)
	  )
	  .addView(new google.picker.DocsView()
		.setIncludeFolders(true)
		.setOwnedByMe(false)
		.setSelectFolderEnabled(true)
      )
	  .enableFeature(google.picker.Feature.MULTISELECT_ENABLED)
	  .setTitle(I18n.t('js_translations.integrations.google_drive.title'))
	  .setCallback(pickerCallback)
	  .build();
	picker.setVisible(true);
}
function pickerCallback(data){
	if (data.action == google.picker.Action.PICKED) {
		var picker_data = data;
		if(data["action"] == "picked")
		{
			insertPermission(picker_data);
		}	
	}
}
function insertPermission(data){ 
    var body = {'type': I18n.t('js_translations.integrations.google_drive.user_type'),
				'role': I18n.t('js_translations.integrations.google_drive.user_role'),
				'emailMessage' : I18n.t('js_translations.integrations.google_drive.emailMessage'),
				'sendNotificationEmails' : true };
		data.docs.each(function(i,index){	
			var request = window.gapi.client.drive.permissions.create({
				'fileId': i.id,
				'resource': body
			});
			request.execute();
	 });	
  window.gdrive.Options(data);
}


var googleDrive = {
	modal_load: "#link-new-ticket-to-problem.modal,#link-new-ticket-to-change.modal,#child_ticket.modal,#l-n-c-p.modal,#l-n-r-c.modal,.ticket_list #bulk.modal",

	parseScript: function(){
		$LAB.script('https://apis.google.com/js/api.js', 'https://accounts.google.com/gsi/client').wait(function(){
			gapi.load('picker');
			gapi.load('client',onClientLoaded);
		});
		jQuery('#child_ticket').on('hide.bs.modal', function(e){
			jQuery("#child_ticket").removeClass("parent_z_index");
		});
	}
};
function onClientLoaded(){
	gapi.client.load('drive','v3');
}
function initdrive(inp){
	var self = this;
	if(jQuery(googleDrive.modal_load).length){
		jQuery(googleDrive.modal_load).addClass("parent_z_index");
		jQuery(".modal-backdrop").addClass("child_z_index");
	}
	gdrive.authenticateWithGoogle(gdrive_id,gdrive_key,function(data){
		if(typeof Helpdesk === 'object' && Helpdesk.Multifile.addFileToList) {
			data.docs.each(function(i,index){
				inputElement = jQuery(inp).data('holder');
				jQuery('#'+inputElement)
					.val(JSON.stringify({link: i.url,name: i.name, provider: 'google_drive'}))
					.data('filename', i.name)
					.data('provider', 'google_drive');
				Helpdesk.Multifile.addFileToList(jQuery('#'+inputElement));
				newInput = Helpdesk.Multifile.duplicateInput(jQuery('#'+inputElement, document));
				jQuery(inp, document).data('holder',newInput.attr('id'));
			})
		}
		else {
			self.captureGoogleDocs(data.docs);
		}
	})
}