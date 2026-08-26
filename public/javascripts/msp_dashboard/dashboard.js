!(function($){

	function HBSComponent(options) { 
    this.$el = jQuery(options.el);
    var htmlString = options.compiledTemplateFn(options.data || '');
    options.append
    ?  this.$el.append(htmlString)
    : (options.replace 
            ? this.$el.replaceWith(htmlString)
            : this.$el.html(htmlString) 
    );                                                                                                   
	}

	window.MspDashboard = function(){};

	MspDashboard.prototype = {

		init: function() {
			this.pageNo = 1;
			this.accountArray = [];
			this.offset = 5;
			this.totalPages;
			this.lastAccount = false;
			this.dataLoading = false;
			this.attachEvents();
			this.getAccountList();
		},

		getAccountList: function(){
			var self = this;
			var endOffset;
			$.ajax({
				url: '/msp_dashboard/accounts',
				type: "GET",
				success: function(data){
					self.accountArray = data;
					self.totalPages = Math.ceil(data.length / self.offset);
					endOffset = self.getEndOffset();
					self.generateMspDashboard(data, 0, endOffset);
				}
			});
		},

		attachEvents: function(){
			var self = this;
			var scrollElementTop,
			dashboardContainer = $("#dashboard-container"), 
			accountsContainer = $("#msp-account-list"),
			distance,
			scrollerHeight, startOffset, endOffset;
			$('#dashboard-container').on('scroll',function(e){
				scrollElementTop = (e.target == document) ? $(document).scrollTop() : $(e.target).scrollTop();
				distance = accountsContainer.outerHeight();
				scrollerHeight = dashboardContainer.outerHeight();
				if(self.pageNo <= self.totalPages){
					if (((scrollerHeight + scrollElementTop) > distance) && !self.dataLoading){
						self.dataLoading = true;
						endOffset = self.getEndOffset();
						startOffset = (self.pageNo - 1) * self.offset;
						$('#loader').addClass("loading");
						self.generateMspDashboard(self.accountArray, startOffset, endOffset);
					}
				}
			});
		},

		getEndOffset: function(){
			var endOffset;
			if(this.pageNo == this.totalPages){
						endOffset = this.accountArray.length;
			}else{
						endOffset = this.pageNo * this.offset;
			}
			return endOffset;
		},


		generateMspDashboard: function(accounts, startOffset, endOffset){
			this.lastAccount = false;
			for (var i = startOffset; i < endOffset; i++) {
				this.lastAccount = (i == endOffset-1);
				this.getTicketDetailsFromAcc('/msp_dashboard/summary', accounts[i].full_domain, accounts[i].logo_url, accounts[i].name, accounts[i].url);
			}
			this.pageNo++;
			if(this.pageNo > this.totalPages){
				$('#dashboard-container').off('scroll'); //remove the on scroll hook here
			}
		},

		getTicketDetailsFromAcc: function(account_url, domain_name, logo_url, account_name, url){
			var self = this;
			$.ajax({
				url: account_url,
				type: "GET",
				data: {'domain': domain_name},
				dataType: 'json',
				success: function(data){
					self.getGroupedObject(data, logo_url, account_name, url);
				}
			});

		},

		generateRow: function(data){
			var template = HBSUtils.getTemplate('msp_dashboard/dashboard_row');
			HBSComponent({
				el: '#msp-account-list', 
				compiledTemplateFn: template, 
				data: data,
				append: true
			});
			if(this.lastAccount){
				$('#loader').removeClass("loading");
				this.dataLoading = false;
			}
		},

		getGroupedObject: function(data, logo_url, acc_name, url){
			var mergedObj = {};
			var accountData = {};
			accountData['logo'] = logo_url;
			accountData['account_name'] = acc_name;
			accountData['account_url'] = url;
			mergedObj = $.extend({}, data, accountData);
			this.generateRow(mergedObj);
		}

	};
})(window.jQuery);