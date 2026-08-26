var BatchbookWidget = ProtoClass.create();
BatchbookWidget.prototype= {

	initialize:function(batchbookBundle){
		jQuery("#batchbook_widget").addClass('loading-fb');
		batchbookWidget = this;
		batchbookBundle.app_name = "Batchbook";
		batchbookBundle.widget_name = "batchbook_widget";
		batchbookBundle.username = batchbookBundle.k;
		if(batchbookBundle.ver == "new"){
			batchbookBundle.auth_type = "UAuth"
			batchbookBundle.url_token_key = "auth_token"
			batchbookBundle.ssl_enabled = true;
		}
		this.batchbookBundle = batchbookBundle;
		this.freshdeskWidget = new Freshdesk.CRMWidget(batchbookBundle, batchbookWidget);
	},

	get_contact_request: function() {
		if(this.batchbookBundle.ver == "new")
			return {rest_url: "api/v1/people.json?email=" + this.batchbookBundle.reqEmail};
		else
			return {rest_url: "service/people.json?email=" + this.batchbookBundle.reqEmail};
	},	

	parse_contact: function(resJson){
	if(this.batchbookBundle.ver == 'new')
		return this.parse_for_bb2(resJson);

	if((typeof resJson == 'string') && resJson.indexOf("<!DOCTYPE")==0)
	{
		this.freshdeskWidget.alert_failure("Could not fetch data from " + this.batchbookBundle.domain + "\n\nPlease verify your integration settings and try again.");
		return;
	}
	contacts = [];
	resJson.each( function(contact) {
		bAddressAvailableForDisplay = false; 
		type = contact.person ? "Person" : "Company";
		contact = contact.person || contact.company;
		title = contact.title;
		var cLink = "http://" + this.batchbookBundle.domain + "/contacts/show/" + contact.id;
		var companyLink = contact.company_id ? ("http://" + this.batchbookBundle.domain + "/contacts/show/" + contact.company_id) : "";
		fullName = (contact.first_name || "") + " " +(contact.last_name || "");
		companyName = contact.company || "";
		companyId = contact.company_id || "";
		if(contact.locations)
		{
			var primaryIndex = -1, workIndex = -1, homeIndex = -1;
			for(var i=0; i<contact.locations.length; i++){
				if(contact.locations[i].location.primary)
					primaryIndex = i;
				if((contact.locations[i].location.label == "work") || (contact.locations[i].location.label == "main"))
					workIndex = i;
				if(contact.locations[i].location.label == "home")
					homeIndex = i;
			}
			 
			phone = contact.locations[primaryIndex].location.phone;
			mobile = contact.locations[primaryIndex].location.cell;
			
			street_1 = contact.locations[primaryIndex].location.street_1;
			street_2 = contact.locations[primaryIndex].location.street_2;
			 
			if(isValidStreet(street_1) || isValidStreet(street_2)){
				 
				street = (isValidStreet(street_1) ? (street_1 + ", " ) : "") + (isValidStreet(street_2) ? street_2 : "") ;
				if(typeof(street)!='string' || street.length==0)
					street = "";
				city = contact.locations[primaryIndex].location.city || "";;
				state = contact.locations[primaryIndex].location.state || "";;
				country = contact.locations[primaryIndex].location.country || "";;
				postal_code = contact.locations[primaryIndex].location.postal_code || "";; 
				bAddressAvailableForDisplay = true;
				addressType = DEFAULT_ADDRESS;
			}
			 
			if((workIndex != -1) && (workIndex != primaryIndex)){
				 
				newPhone = contact.locations[workIndex].location.phone;
				newMobile = contact.locations[workIndex].location.cell;
				phone = phone || (newPhone ? (newPhone + workMark) : null);
				mobile = mobile || (newMobile ? (newMobile + workMark) : null);
				street_1 = contact.locations[workIndex].location.street_1;
				street_2 = contact.locations[workIndex].location.street_2;
				if(!bAddressAvailableForDisplay && (isValidStreet(street_1) || isValidStreet(street_2))){
					street = (isValidStreet(street_1)? (street_1 + ", " ) : "") + (isValidStreet(street_2)?street_2:"");
					if(typeof(street)!='string' || street.length==0)
						street = "";
					city = contact.locations[workIndex].location.city || "";
					state = contact.locations[workIndex].location.state || "";
					country = contact.locations[workIndex].location.country || "";
					postal_code = contact.locations[workIndex].location.postal_code || "";
					bAddressAvailableForDisplay = true;
					addressType = WORK_ADDRESS;
				}
			}
			 
			if((homeIndex != -1) && (homeIndex != primaryIndex)){
				 
				newPhone = contact.locations[homeIndex].location.phone;
				newMobile = contact.locations[homeIndex].location.cell;
				phone = phone || (newPhone ? (newPhone + homeMark) : null);
				mobile = mobile || ( newMobile ? (newMobile + homeMark) : null);
				street_1 = contact.locations[homeIndex].location.street_1;
				street_2 = contact.locations[homeIndex].location.street_2;
				if(!bAddressAvailableForDisplay && (isValidStreet(street_1) || isValidStreet(street_2))){
					street = (isValidStreet(street_1)? (street_1 + ", " ) : "") + (isValidStreet(street_2)?street_2:"");
					if(typeof(street)!='string' || street.length==0)
						street = "";
					city = contact.locations[homeIndex].location.city || "";
					state = contact.locations[homeIndex].location.state || "";
					country = contact.locations[homeIndex].location.country || "";
					postal_code = contact.locations[homeIndex].location.postal_code || "";
					bAddressAvailableForDisplay = true;
					addressType = HOME_ADDRESS;
				}
			}


		}
		 
		address = bAddressAvailableForDisplay ? batchbookWidget.getFormattedAddress(street.fs_escapeHTML(), city.fs_escapeHTML(), state.fs_escapeHTML(), country.fs_escapeHTML(), postal_code.fs_escapeHTML()) : "";
		_address_type_span = "";
		if(bAddressAvailableForDisplay){
			if(addressType == WORK_ADDRESS)
				_address_type_span = workMark;
			else if(addressType == HOME_ADDRESS)
				_address_type_span = homeMark;
		}
		 
		title = (title) ? (title) : (companyLink ? "Works" : "") ;
		var cPhone = (phone) ? phone : "N/A";
		var cMobile = mobile ? mobile : "N/A";
		var cAddress = (address) ? address : "N/A";
		var cType = type;
		
		contacts.push({	name: fullName.fs_escapeHTML(),
						url: cLink.fs_escapeHTML(),
						designation: title.fs_escapeHTML(),
						company: companyName.fs_escapeHTML(),
						company_id: companyId,
						company_url: companyLink.fs_escapeHTML(),
						address: cAddress,
						address_type_span: _address_type_span.fs_escapeHTML(),
						phone: cPhone.fs_escapeHTML(),
						mobile: cMobile.fs_escapeHTML()
					});
		});
	return contacts;
	},

	parse_for_bb2: function(resJson){
		people = resJson.people;
		contacts = [];
		crm_widget = this;
		people.each(function(contact){
			fullName = trim((contact.first_name || "") + " " +(contact.middle_name || ""));
			fullName = trim((fullName || "") + " " +(contact.last_name || ""));
			cLink = "http://" + this.batchbookBundle.domain + "/contacts/" + contact.id;
			companyLink = "http://" + this.batchbookBundle.domain + "/contacts/" ;
			companyName = ""; title = ""; companyId=0;
			contact.company_affiliations.each(function(aff){
				if(aff.current || aff.primary)
				{	companyId = aff.company_id;
					companyName = aff.company_name;
					title = aff.job_title;
					companyLink += aff.company_id;
				}
			});
			cAddress = null; _address_type_span = "", addr_type = null;
			contact.addresses.each(function(address){
				if(addr_type && ((addr_type!='home' || address.label!='work') && (addr_type!='work' || !address.primary)))
					return;
				street_1 = address.address_1; 
				street_2 = address.address_2;
				city = address.city || "";
				state = address.state || "";
				country = address.country || "";
				postal_code = address.postal_code || "";
				street_1 = (street_1 && street_1.length) ? street_1 : "";
				street_2 = (street_2 && street_2.length) ? street_2 : "";
				street = (isValidStreet(street_1) ? (street_1 + ", " ) : "") + (isValidStreet(street_2) ? street_2 : "") ;
				if(typeof(street)!='string' || street.length==0)
					street = "";
				cAddress = crm_widget.getFormattedAddress(street.fs_escapeHTML(), city.fs_escapeHTML(), state.fs_escapeHTML(), country.fs_escapeHTML(), postal_code.fs_escapeHTML());
				_address_type_span = address.primary?"":label_mark(address.label);
				addr_type = address.label;
			});

			cPhone = null, cMobile = null;
			phone_type = null; mobile_type = null;
			contact.phones.each(function(phone){
				if(phone.label == 'mobile'){
					if(!cMobile || phone.primary){
						cMobile = phone.number;
				}	}
				else{
					if(!cPhone || (phone_type=='home' && phone.label=='work') || phone.primary){
						phone_type=phone.label; cPhone = phone.number + ((!phone.primary) ? label_mark(phone.label.fs_escapeHTML()) : "");
				}	}
			});

			title = (title) ? (title) : ""  ;
			var cPhone = (cPhone) ? cPhone : "N/A";
			var cMobile = cMobile ? cMobile : "N/A";
			var cAddress = (cAddress) ? cAddress : "N/A";
			
			
			title = (title) ? (title) : ""  ;
            var cPhone = (cPhone) ? cPhone : "N/A";
            var cMobile = cMobile ? cMobile : "N/A";
            var cAddress = (cAddress) ? cAddress : "N/A";
             
			contacts.push({
				name: fullName.fs_escapeHTML(),
				url: cLink.fs_escapeHTML(),
				designation: title.fs_escapeHTML(),
				company: companyName.fs_escapeHTML(),
				company_id: companyId,
				company_url: companyLink.fs_escapeHTML(),
				address: cAddress,
				address_type_span: _address_type_span,
				phone: cPhone,
				mobile: cMobile.fs_escapeHTML()
			});

		});
		return contacts;
	},

	getFormattedAddress:function(street, city, state, country, pincode){
		street = (street) ? (street + "<br />")  : "";
		city = (city) ? (city)  : "";
		state = (state) ? (state)  : "";
		country = (country) ? (country)  : "";
		pincode = (pincode) ? (pincode)  : "";

		var line1 = street;
		
		var line2 = city;
		if(state.length>0){
			if(pincode.length>0){
				if(city.length>0)
					line2 += "<br>";
				else
					line2 = state + ', ' + pincode + '<br>';
			}
			else
				line2 += ", " + state + "<br>";
		}
		else{
			if(pincode.length>0)
				line2 += ", " + pincode + "<br>";
			else
				line2 += "<br>";
		}

		if(city.length>0 && state.length>0 && pincode.length>0){
			var line3 = ( state + ', ' + pincode + '<br>' );
		} else { var line3 = ''; }
		
		line4 = country;

		var address = line1 + line2 + line3 + line4;
		address = address || "" ;
		return address;
	}
};

workMark = "<span title='Work' class='contact-location'>(W)</span>";
homeMark = "<span title='Home' class='contact-location'>(H)</span>";
var DEFAULT_ADDRESS = 0, WORK_ADDRESS = 1, HOME_ADDRESS = 2;

var batchbookWidget = new BatchbookWidget(batchbookBundle);

function isValidStreet(s){
	if(s){
		s = s.replace(/^\s+|\s+$/g, "");
		if (s.length>0)
			return true;
	}
	return false;
}

function label_mark(label){
	f_l = label.charAt(0).toUpperCase();
	return "<span title='" + f_l + label.substring(1, label.length)+"' class='contact-location'>("+ f_l +")</span>";
}



