function Approvals(EOB){
    this.EOB = EOB;
    function ApiCaller(type, url, data , prefix ) {
        prefix = prefix?prefix:"/api/_/";
        return jQuery.ajax({
            type: type,
            contentType: 'application/json; charset=utf-8',
            url: prefix + url,
            data: data?stringify(data):data
        });


        function stringify(data){
            var str = JSON.stringify(data);
            return str;
        }
    };

    this.allFields = [];

    this.fields = {
        reporting_manager: null,
        department: null
    };
    this.auto_approve = null;

    this.fromServer = {
        fields :{
          reporting_manager: null,
          department: null
        },
        auto_approve: null
    };

    this.hasDirtyAttributes = function () {
        return !_.isEqual(this.fromServer,{fields:this.fields,auto_approve:this.auto_approve});
    };

    this.apiGetter = ApiCaller("GET","employee_onboarding/approvals");
    // this.apiFields = ApiCaller("GET", "onboarding_forms/1");
    this.apiFields = this.EOB.getActor(1).form.load();

    this.save = function(){
        var self = this;
        return new Promise(function(resolve,reject){
            if(!self.hasDirtyAttributes()) {
                resolve(self);
                return;
            }
            ApiCaller("PUT","employee_onboarding/approvals",{
                fields:self.fields,
                auto_approve:self.auto_approve
            }).then(function(resp){
                self._feedFromServer(resp.approvals);
                resolve(resp);
            }).fail(reject);
        });
    };

    this._feedFromServer = function(resp){
        this.fromServer = resp;
        this.rollback();
    };

    this.load = function() {
        var self = this;
        return new Promise(function (resolve,reject) {
            Promise.all([self.apiGetter,self.apiFields]).then(function(resp){
                resp[0].approvals && self._feedFromServer(resp[0].approvals);
                self.allFields = resp[1].fields;
                resolve(self);
            });
        });
    };

    this.rollback = function(){
        this.fields = _.clone(this.fromServer.fields);
        this.auto_approve = _.clone(this.fromServer.auto_approve);
    };

}
