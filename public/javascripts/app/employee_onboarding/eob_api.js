//Default field for initiator form
function getInitiatorDefaultField() {
    return [{
        action: "create",
        choices: [],
        custom: true,
        field_options: {visible_in_portal: "true", pdf: "true", visible_in_public: false, bot_question: ""},
        fields: [],
        id: null,
        label: I18n.t("js_translations.employee_onboarding.default_fields.employee_name"),
        parent_id: null,
        placeholder: I18n.t("js_translations.employee_onboarding.default_fields.employee_name_placeholder"),
        position: 1,
        required: false,
        required_for_closure: false,
        type: 1001,
        visible: true,
    }, {
        action: "create",
        choices: [],
        custom: true,
        field_options: {visible_in_portal: "true", pdf: "true", visible_in_public: false, bot_question: ""},
        fields: [],
        id: null,
        label: "Job Title",
        parent_id: null,
        placeholder: "",
        position: 2,
        required: false,
        required_for_closure: false,
        type: 1001,
        visible: true,
    }, {
        action: "create",
        choices: [],
        custom: true,
        field_options: {visible_in_portal: "true", date_only: "true", pdf: "true", visible_in_public: false, bot_question: ""},
        fields: [],
        id: null,
        label: I18n.t("js_translations.employee_onboarding.default_fields.doj"),
        parent_id: null,
        placeholder: I18n.t("js_translations.employee_onboarding.default_fields.doj_placeholder"),
        position: 3,
        required: false,
        required_for_closure: false,
        type: 1007,
        visible: true,
    }, {
        action: "create",
        choices: [],
        custom: true,
        field_options: {visible_in_portal: "true", pdf: "true", visible_in_public: false, data_source: "6", bot_question: ""},
        fields: [],
        id: null,
        label: I18n.t("js_translations.employee_onboarding.default_fields.department_name"),
        parent_id: null,
        placeholder: I18n.t("js_translations.employee_onboarding.default_fields.department_name_placeholder"),
        position: 4,
        required: false,
        required_for_closure: false,
        type: 501,
        visible: true,
    },{
        action: "create",
        choices: [],
        custom: true,
        field_options: {visible_in_portal: "true", pdf: "true", visible_in_public: false, data_source: "1", bot_question: ""},
        fields: [],
        id: null,
        label: I18n.t("js_translations.employee_onboarding.default_fields.location"),
        parent_id: null,
        placeholder: I18n.t("js_translations.employee_onboarding.default_fields.location_placeholder"),
        position: 5,
        required: false,
        required_for_closure: false,
        type: 501,
        visible: true,
    }];
}

// For making HTTP network requests
function ApiCaller(type, url, data , prefix, shouldStringify) {

    prefix = prefix?prefix:"/api/_/";
    return jQuery.ajax({
        type: type,
        contentType: 'application/json; charset=utf-8',
        url: prefix + url,
        data: data?stringify(data):data
    });

    function stringify(data){
        if(shouldStringify) return ItilUtil.protoJSONStringify(data); // Exceptional case for Forms update
        var str = JSON.stringify(data);
        return str;
    }
}


function EobActor( actor ){
    var _this  = this;
    this.name = null;
    this.id = null;
    this.form = new EobForm(this);
    this.visibleFields = [];
    this.email = {
        subject: "",
        message: "",
        options: null
    };
    this.items_visible = null;

    this.rollback = function(){
        this.name = this.fromServer.name;
        this.id = this.fromServer.id;
        this.visibleFields = this.fromServer.visibleFields;
        this.email = this.fromServer.email;
        this.items_visible = this.fromServer.items_visible;
        return this;
    };

    this.set = function(attr,val){
        this[attr] = val;
    };

    this.delete = function(){
        if(!this.id) return;
        return new Promise(function(resolve, reject){
            ApiCaller("DELETE","employee_onboarding/actors/"+_this.id).then(function(resp){
                var index = -1;
                EobActor._list.some(function(actor, i) { 
                    if(actor.id == _this.id) {
                        index = i;
                        return true;
                    }
                });
                EobActor._list.splice(index,1);
                EobActor._list[0].form.load(true).then(function(FORM){
                    var fields = _.pluck(FORM.fields,'id');
                    EobActor._list.forEach(function (actor) {
                        actor.visibleFields = _.intersection(actor.visibleFields,fields);
                    });
                });
                resolve(resp);
            }).fail(reject);
        });
    };

    this.isInitiator = function(){
        return this.id == 1;
    };

    this._feedValues = function(actor){
        actor = actor || {};
        this.fromServer = this.fromServer || {};
        this.fromServer.id = actor.id || null;
        this.fromServer.name = actor.name || null;
        this.fromServer.visibleFields = actor.visible_initiator_fields || [];
        this.fromServer.email = actor.email || {};
        this.fromServer.items_visible = actor.items_visible;
        this.rollback();
        return this;
    };

    this._feedValues(actor);

    this.hasDirtyAttributes = function () {
        var fs = this.fromServer;
        return fs.name != this.name || !_.isEqual(fs.email,this.email) || !_.isEqual(fs.visibleFields,this.visibleFields) || fs.items_visible != _this.items_visible;
    };


    this.save = function(){
        return new Promise(function( resolve, reject ){
            if( _this.id && _this.hasDirtyAttributes()){
                ApiCaller("PUT",'employee_onboarding/actors/'+_this.id,{
                    name: _this.name,
                    email: _this.email,
                    visible_initiator_fields: _this.visibleFields || [],
                    items_visible: _this.items_visible
                }).then(function( resp ){
                    _this._feedValues( resp.actor ); // or resp.actor
                    EobActor._list[0].form.isLoaded = false;
                    resolve( _this );
                }).fail(reject);
            }
            else if(_this.id){
                resolve(_this);
            }
            else {
                ApiCaller("POST",'employee_onboarding/actors/',{
                    name: _this.name,
                    email: _this.email,
                    visible_initiator_fields: _this.visibleFields || [],
                    items_visible: true //By default items_visible will be true for a new actor
                }).then(function(resp){
                    _this._feedValues( resp.actor );// or resp.actor
                    EobActor.prototype._push( _this );
                    EobActor._list[0].form.load(true);
                    resolve( _this );
                }).fail(reject);
            }
        });
    }
}


EobActor.prototype._push = function( actor ){
    if(!EobActor._list) EobActor._list = [];
    EobActor._list.push( actor );
    return actor;
};

EobActor.prototype._clear = function( ){
    EobActor._list = [];
};




function EobUIWorker( EOBWorkerInstance ){
    this.EOB = EOBWorkerInstance;
    this.shouldShowWizard = function(){
        return this.EOB.getActors().length;
    };
}

function EobWorker(){
    var self = this;
    this.active = false;
    this.isLoaded = false;
    this.groups = {
        agent: [],
        requester: []
    };
    this.waitingRequests = false;

    this.allGroups = {
        agent: [],
        requester:[]
    };
    

    this.fromServer = { // recent data form server
      active : false,
      groups: {
          agent: [],
          requester: []
      }
    };

    this.loadApi = ApiCaller("GET", "employee_onboarding/about" );

    this.ui = new EobUIWorker(this); // will be deprecated. move to UI
    this.UI = this.ui;
    this.Actor = EobActor;
    this.getInitiatorDefaultField = getInitiatorDefaultField;

    // methods
    this.toggle = function () {
        this.active = !this.active;
        return this;
    };

    this.saveStatus = function(){
        return new Promise( function( resolve ,reject){
            if(self.fromServer.active == self.active){
                resolve(self);
                return;
            }
            ApiCaller("POST", "employee_onboarding/toggle", {
                active: self.active
            }).then(function(resp){
                self.active  = resp.active;
                self.fromServer.active = resp.active;
                resolve(self);
            });
        });
    };

    this.saveGroups = function (selectedGroups){
        return new Promise(function( resolve ){
            if(_.isEqual(self.fromServer.groups, selectedGroups)){
                resolve(self);
                return;
            }
            var groups = {};
            for(var group in selectedGroups) {
                groups[group] = selectedGroups[group].map(function(option){
                    return option.id;
                });
            }
            ApiCaller("PUT","employee_onboarding/initiator_groups", groups)
                .then(function(response){
                    self.fromServer.groups = {
                        agent: response.groups,
                        requester: response.requester_groups
                    }
                    resolve(self);
                });
        });
    };

    this.save = function(){
        var self = this;
        return new Promise(function(resolve){
            self.saveStatus().then(function(){
                resolve(self);
            });
        });
    };

    this.rollback = function() {
        this.active = this.fromServer.active;
        this.groups = this.fromServer.groups;
        this.waitingRequests = this.fromServer.waitingRequests;
    };

    this.getActors = function(){
        return this.Actor._list || [];
    };

    this.getActor = function(id){
        return _.find(EobActor._list, function(actor){
            return actor.id == id;
        });
    };

    this.load = function () {
        return new Promise(function( resolve,reject){
            return self.loadApi.then(function( resp ){
                self.fromServer.active = resp.active;
                self.fromServer.groups = {
                    agent: resp.groups.groups || [],
                    requester: resp.groups.requester_groups || []
                };
                self.fromServer.waitingRequests = resp.waiting_requests;
                self.rollback();
                self.Actor.prototype._clear();
                resp.actors.each(function( actor ){
                    self.Actor.prototype._push(new self.Actor(actor));
                });
                resolve(self);
            });
        });
    };

}


function EobForm( actor ){
    var _this = this;
    this.actor = actor;
    this.fields = [];
    this.fromServer = {
        fields: []
    };
    this.isLoaded = false;
    
    this.getURL = function(){
        return 'employee_onboarding/actors/'+ this.actor.id +'/form';
    };

    this.rollback = function(){
        this.fields = this.fromServer.fields;
    };

    this._feedValues = function( res ){
        this.fromServer.fields = res.fields;
        this.rollback();
    };

    this.load = function(reload){
        return new Promise(function(resolve, reject){
            if(_this.isLoaded && !reload){
                resolve(_this);
            }
            else{
                ApiCaller('GET',_this.getURL()).then(function (resp) {
                    _this._feedValues( resp );
                    _this.isLoaded = true;
                    resolve(resp);
                }).fail(reject);
            }

        });
    };

    this.hasDirtyAttributes = function () {
       var isAnyDeletion =  _.some(this.fields,function(field){
            return field.action=="delete"
       });

       if(isAnyDeletion) return true;
        // Removed "action", "parent_id"

        var comp_map = function(x){
            return _.pick(x,EobForm.prototype.comp_fields);
        };

        return  !_.isEqual(this.fromServer.fields.map(comp_map).sort(),this.fields.map(comp_map).sort());
    };

    function cleanify(fields){
        fields.forEach(function(field){
            Object.keys(field).forEach(function(key){
                if(Array.isArray(field[key])){
                    field[key] = field[key].toArray();
                }
            });
        });

        return fields;
    }
    this.save = function () {
        return new Promise(function (resolve, reject) {
            if(!_this.hasDirtyAttributes()) {
                resolve(_this);
                return;
            }


            ApiCaller("PUT",_this.getURL(),{fields: cleanify(_this.fields)},null,true).then(function (resp) {
                _this._feedValues( resp);
                resolve(resp);
            }).fail(reject);
        });

    };
}

EobForm.prototype.comp_fields = ["name", "type", "custom", "editable", "position",
    "deleted", "required", "visible", "column_type_blob",
    "nodegroup_skip", "validatable", "builder", "internal", "field_class",
    "link", "placeholder", "id", "account_id", "form_id", "column_name", "label",
    "field_options", "choices", "fields", "regex"];

