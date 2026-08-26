//Default field for initiator form
var initiatorDefaultFields = [
    {
        label: I18n.t('js_translations.employee_offboarding.default_fields.employee_email'),
        name: 'cf_employee_email',
        custom: false,
        placeholder: I18n.t('js_translations.employee_offboarding.default_fields.employee_email_placeholder'),
        required: true,
        editable: false,
        field_options: {
            visible_in_portal: 'true',
            content_name: '',
            pdf: 'true',
            visible_in_public: false,
            data_source: '5',
            conditions: {
                agent: [], requester: []
            },
            same_as_agent: 'true',
            required_for_create: 'false',
            required_for_closure: 'false',
            bot_question: ''
        },
        visible: true,
        required_for_closure: false,
        id: null,
        choices: [],
        action: 'create',
        type: 501,
        fields: [],
        position: 1,
        parent_id: null
    },
    {
        action: 'create',
        choices: [],
        custom: true,
        field_options:
        {
            visible_in_portal: 'true',
            pdf: 'true',
            visible_in_public: false,
            bot_question: ''
        },
        fields: [],
        id: null,
        label: I18n.t('js_translations.employee_onboarding.default_fields.employee_name'),
        name: 'cf_employee_name',
        parent_id: null,
        placeholder: I18n.t('js_translations.employee_onboarding.default_fields.employee_name_placeholder'),
        position: 2,
        required: false,
        required_for_closure: false,
        type: 1001,
        visible: true,
    },
    {
        action: 'create',
        choices: [],
        custom: true,
        field_options:
        {
            visible_in_portal: 'true',
            pdf: 'true',
            visible_in_public: false,
            data_source: '6',
            bot_question: ''
        },
        fields: [],
        id: null,
        label: I18n.t('js_translations.employee_onboarding.default_fields.department_name'),
        name: 'cf_department',
        parent_id: null,
        placeholder: I18n.t('js_translations.employee_onboarding.default_fields.department_name_placeholder'),
        position: 3,
        required: false,
        required_for_closure: false,
        type: 501,
        visible: true,
    },
    {
        action: 'create',
        choices: [
        {
            custom: true,
            dependent_ids: {},
            editable: false,
            field_id: null,
            id: null,
            internal_name: null,
            position: 1,
            type: null,
            value: I18n.t('js_translations.employee_offboarding.default_fields.seperation_type_options.option_1'),
        },
        {
            custom: true,
            dependent_ids: {},
            editable: false,
            field_id: null,
            id: null,
            internal_name: null,
            position: 2,
            type: null,
            value: I18n.t('js_translations.employee_offboarding.default_fields.seperation_type_options.option_2'),
        },
        {
            custom: true,
            dependent_ids: {},
            editable: false,
            field_id: null,
            id: null,
            internal_name: null,
            position: 3,
            type: null,
            value: I18n.t('js_translations.employee_offboarding.default_fields.seperation_type_options.option_3'),
        },
        {
            custom: true,
            dependent_ids: {},
            editable: false,
            field_id: null,
            id: null,
            internal_name: null,
            position: 4,
            type: null,
            value: I18n.t('js_translations.employee_offboarding.default_fields.seperation_type_options.option_4'),
        },
        {
            custom: true,
            dependent_ids: {},
            editable: false,
            field_id: null,
            id: null,
            internal_name: null,
            position: 5,
            type: null,
            value: I18n.t('js_translations.employee_offboarding.default_fields.seperation_type_options.option_5'),
        }],
        custom: true,
        field_options:
        {
            pdf: 'true',
            required_for_closure: 'false',
            required_for_create: 'false',
            visible_in_portal: 'true',
            visible_in_public: 'false'
        },
        fields: [],
        id: null,
        label: I18n.t('js_translations.employee_offboarding.default_fields.separation_type'),
        name: 'cf_separation_type',
        parent_id: null,
        placeholder: I18n.t('js_translations.employee_offboarding.default_fields.separation_type_placeholder'),
        position: 4,
        required: false,
        required_for_closure: false,
        type: 1003,
        visible: true,
    },
    {
        action: 'create',
        choices: [],
        custom: true,
        field_options:
        {
            visible_in_portal: 'true',
            date_only: 'true',
            pdf: 'true',
            visible_in_public: false,
            bot_question: ''
        },
        fields: [],
        id: null,
        label: I18n.t('js_translations.employee_offboarding.default_fields.last_working_day'),
        name: 'cf_last_working_date_date',
        parent_id: null,
        placeholder: I18n.t('js_translations.employee_offboarding.default_fields.last_working_day_placeholder'),
        position: 5,
        required: false,
        required_for_closure: false,
        type: 1007,
        visible: true,
    },
    {
        action: 'create',
        choices: [],
        custom: true,
        field_options:
        {
            visible_in_portal: 'true',
            pdf: 'true',
            visible_in_public: false,
            bot_question: ''
        },
        fields: [],
        id: null,
        label: I18n.t('js_translations.employee_offboarding.default_fields.mobile_phone_number'),
        name: 'cf_mobile_phone_number',
        parent_id: null,
        placeholder: I18n.t('js_translations.employee_offboarding.default_fields.mobile_phone_number_placeholder'),
        position: 6,
        required: false,
        required_for_closure: false,
        type: 1001,
        visible: true,
    },
    {
        action: 'create',
        choices: [],
        custom: true,
        field_options:
        {
            visible_in_portal: 'true',
            pdf: 'true',
            visible_in_public: false,
            data_source: '1',
            bot_question: ''
        },
        fields: [],
        id: null,
        label: I18n.t('js_translations.employee_onboarding.default_fields.location'),
        name: 'cf_location',
        parent_id: null,
        placeholder: I18n.t('js_translations.employee_onboarding.default_fields.location_placeholder'),
        position: 7,
        required: false,
        required_for_closure: false,
        type: 501,
        visible: true,
    }
];


window['initiatorDefaultFields'] = initiatorDefaultFields;

// For making HTTP network requests
function ApiCaller(type, url, data, shouldStringify) {
    return privateApiAjax({
        type: type,
        url: API_V2_PATH+'/' + url,
        data: data ? stringify(data): data
    });

    function stringify(data){
        if(shouldStringify) return ItilUtil.protoJSONStringify(data); // Exceptional case for Forms update
        var str = JSON.stringify(data);
        return str;
    }
}

function EofActor( actor ){
    var _this  = this;
    this.name = null;
    this.id = null;
    this.form = new EofForm(this);
    this.visibleInitiatorFields = [];
    this.email = {
        subject: '',
        message: '',
        options: null
    };
    this.fields = [];

    this.rollback = function(){
        this.name = this.fromServer.name;
        this.id = this.fromServer.id;
        this.visibleInitiatorFields = this.fromServer.visibleInitiatorFields;
        this.email = this.fromServer.email;
        return this;
    };

    this.set = function(attr,val){
        this[attr] = val;
    };

    this.delete = function(){
        if(!this.id) return;
        return new Promise(function(resolve, reject){
            ApiCaller('DELETE','offboarding/initiator_form/actors/'+_this.id).then(function(resp){
                var index = -1;
                EofActor._list.some(function(actor, i) { 
                    if(actor.id == _this.id) {
                        index = i;
                        return true;
                    }
                });
                EofActor._list.splice(index,1);
                EofActor._list[0].form.load(true).then(function(FORM){
                    var fields = _.pluck(FORM.fields,'id');
                    EofActor._list.forEach(function (actor) {
                        actor.visibleInitiatorFields = _.intersection(actor.visibleInitiatorFields,fields);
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
        this.fromServer.visibleInitiatorFields = actor.visible_initiator_fields || [];
        this.fromServer.email = actor.email || {};
        this.rollback();
        return this;
    };

    this._feedValues(actor);

    this.hasDirtyAttributes = function (data) {
        var fs = this.fromServer;
        if (data && data['visibleInitiatorFields']) {
            this.visibleInitiatorFields = data.visibleInitiatorFields.map((obj) => obj.id);
        }
        return fs.name != this.name || !_.isEqual(fs.email,this.email) || !_.isEqual(fs.visibleInitiatorFields, this.visibleInitiatorFields);
    };

    this.updateOtherFormsActor = function(method, payload, actorParam) {
        ['asset', 'software'].each(function(type){
            ApiCaller(method , 'offboarding/' + type + '_form/actors' + actorParam, payload);
        });
    };

    this.save = function(data) {
        var payload = {
            name: _this.name,
            email: _this.email
        };
        return new Promise(function( resolve, reject ){
            if(_this.id) {
                if (!_this.hasDirtyAttributes(data)) {
                    resolve(_this);
                } else {
                    ApiCaller('PUT','offboarding/initiator_form/actors/' + _this.id,
                        _.extend(payload, { visible_initiator_fields: _this.visibleInitiatorFields || [] })
                    ).then(function(resp) {
                        _this._feedValues(resp.actor);
                        EofActor._list[0].form.isLoaded = false;
                        _this.updateOtherFormsActor('PUT', payload, '/' + _this.id);
                        resolve(_this);
                    }).fail(reject);
                }
            } else {
                ApiCaller('POST','offboarding/initiator_form/actors',
                    _.extend(payload, { visible_initiator_fields: _this.visibleInitiatorFields || [] })
                ).then(function(resp) {
                    _this._feedValues( resp.actor );// or resp.actor
                    EofActor.prototype._push( _this );
                    EofStakeholder.prototype._push(new EofStakeholder(resp.actor));
                    EofActor._list[0].form.load(true);
                    _this.updateOtherFormsActor('POST', payload, '');
                    resolve(_this);
                }).fail(reject);
            }
        });
    };
}

function EofStakeholder( actor ){
    var _this  = this;
    this.name = null;
    this.id = null;
    this.form = new EofStakeholderForm(this);
    this.visibleInitiatorFields = [];
    this.email = {
        subject: '',
        message: '',
        options: null
    };
    this.fields = [];

    this.rollback = function(){
        this.name = this.fromServer.name;
        this.id = this.fromServer.id;
        this.visibleInitiatorFields = this.fromServer.visibleInitiatorFields;
        this.email = this.fromServer.email;
        return this;
    };

    this.set = function(attr,val){
        this[attr] = val;
    };

    this.delete = function(){
        if(!this.id) return;
        return new Promise(function(resolve, reject){
            ApiCaller('DELETE','offboarding/asset_form/actors/'+_this.id, {actor_id: _this.id}).then(function(resp){
                var index = -1;
                EofStakeholder._list.some(function(actor, i) { 
                    if(actor.id == _this.id) {
                        index = i;
                        return true;
                    }
                });
                EofStakeholder._list.splice(index,1);
                ApiCaller('DELETE' , 'offboarding/software_form/actors/'+_this.id, {actor_id: _this.id});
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
        this.fromServer.visibleInitiatorFields = actor.visible_initiator_fields || [];
        this.fromServer.email = actor.email || {};
        this.rollback();
        return this;
    };

    this._feedValues(actor);

    this.hasDirtyAttributes = function (data) {
        var fs = this.fromServer;
        if (data && data['visibleInitiatorFields']) {
            this.visibleInitiatorFields = data.visibleInitiatorFields.map((obj) => obj.id);
        }
        return fs.name != this.name || !_.isEqual(fs.email,this.email) || !_.isEqual(fs.visibleInitiatorFields, this.visibleInitiatorFields);
    };

    this.save = function(data, isEmailSave, skipInitiatorFields) {
        var payload = {
            name: _this.name
        };
        if(isEmailSave) {
            payload = _.extend(payload, { email: _this.email });
        } else if(!skipInitiatorFields) {
            payload = _.extend(payload, { visible_initiator_fields: _this.visibleInitiatorFields || [] });
        }
        return new Promise(function( resolve, reject ){
            if(_this.id) {
                if (!_this.hasDirtyAttributes(data)) {
                    resolve(_this);
                } else {
                    ApiCaller('PUT','offboarding/asset_form/actors/' + _this.id, payload).then(function(resp) {
                        _this._feedValues(resp.actor);
                        ApiCaller('PUT' , 'offboarding/software_form/actors/' + _this.id, payload);
                        resolve(_this);
                    }).fail(reject);
                }
            } else {
                ApiCaller('POST','offboarding/asset_form/actors', payload).then(function(resp) {
                    _this._feedValues( resp.actor );// or resp.actor
                    EofStakeholder.prototype._push( _this );
                    ApiCaller('POST' , 'offboarding/software_form/actors', payload);
                    resolve(_this);
                }).fail(reject);
            }
        });
    };
}

EofActor.prototype._push = function( actor ){
    if(!EofActor._list) EofActor._list = [];
    EofActor._list.push( actor );
    return actor;
};

EofActor.prototype._clear = function( ){
    EofActor._list = [];
};

EofStakeholder.prototype._push = function( actor ){
    if(!EofStakeholder._list) EofStakeholder._list = [];
    EofStakeholder._list.push( actor );
    return actor;
};

EofStakeholder.prototype._clear = function( ){
    EofStakeholder._list = [];
};

function EofUIWorker( EOFWorkerInstance ){
    this.EOF = EOFWorkerInstance;
    this.shouldShowWizard = function(){
        return this.EOF.getActors().length;
    };
}

function EofWorker(){
    var self = this;
    this.active = false;
    this.isLoaded = false;
    this.waiting_requests = false;
    this.initiator_form_active = false;
    this.asset_form_active = false;
    this.software_form_active = false;
    this.asset_ticket_creation = false;
    this.software_ticket_creation = false;
    this.groups = {
        agent: [],
        requester: []
    };
    this.active_stakeholder_id = null;

    // recent data form server
    this.fromServer = { 
        initiator_form_active : false,
        asset_form_active: false,
        software_form_active: false,
        asset_ticket_creation: false,
        software_ticket_creation: false,
        groups: {
            agent: [],
            requester: []
        },
        active_stakeholder_id: null,
        waiting_requests: false
    };

    this.loadApi = ApiCaller('GET', 'offboarding/initiator_form' );
    this.loadActorApi = ApiCaller('GET', 'offboarding/initiator_form/actors');

    this.UI = new EofUIWorker(this);
    this.Actor = EofActor;
    this.Stakeholder = EofStakeholder;
    this.initiatorDefaultFields = initiatorDefaultFields;

    // methods
    this.toggle = function () {
        this.initiator_form_active = !this.initiator_form_active;
        return this;
    };

    this.saveStatus = function() {
        return new Promise( function( resolve ,reject){
            if(self.fromServer.initiator_form_active == self.initiator_form_active){
                resolve(self);
                return;
            }
            ApiCaller('PUT', 'offboarding/initiator_form', {
                initiator_form_active: self.initiator_form_active
            }).then(function(resp){
                self.initiator_form_active  = resp.initiator_form_active;
                self.fromServer.initiator_form_active = resp.initiator_form_active;
                resolve(self);
            });
        });
    };

    this.saveData = function (data){
        return new Promise(function(resolve){
            var groups = {};
            for(var group in data.groups) {
                groups[group] = data.groups[group].map(function(option){ return option.id; });
            }
            var payload = {
                initiator_form_active: self.initiator_form_active,
                asset_form_active: self.asset_form_active,
                software_form_active: self.software_form_active,
                asset_ticket_creation: self.asset_ticket_creation,
                software_ticket_creation: self.software_ticket_creation,
                active_stakeholder_id: self.active_stakeholder_id,
                agent: groups.agent,
                requester: groups.requester
            };

            ApiCaller('PUT','offboarding/initiator_form', payload).then(function(response){
                self.fromServer.initiator_form_active = response.initiator_form_active;
                self.fromServer.asset_form_active = response.asset_form_active;
                self.fromServer.software_form_active = response.software_form_active;
                self.fromServer.asset_ticket_creation = response.asset_ticket_creation;
                self.fromServer.software_ticket_creation = response.software_ticket_creation;
                self.fromServer.groups = response.groups;
                self.fromServer.active_stakeholder_id = response.active_stakeholder_id;
                self.fromServer.waiting_requests = response.waiting_equests
                resolve(self);
            });
        });
    };

    this.save = function() {
        var self = this;
        return new Promise(function(resolve){
            self.saveStatus().then(function() {
                resolve(self);
            });
        });
    };

    this.rollback = function() {
        this.initiator_form_active = self.fromServer.initiator_form_active;
        this.asset_form_active = self.fromServer.asset_form_active;
        this.software_form_active = self.fromServer.software_form_active;
        this.asset_ticket_creation = self.fromServer.asset_ticket_creation;
        this.software_ticket_creation = self.fromServer.software_ticket_creation;
        this.groups = self.fromServer.groups;
        this.active_stakeholder_id = self.fromServer.active_stakeholder_id,
        this.waiting_requests = self.fromServer.waiting_requests
    };

    this.getActors = function(){
        return this.Actor._list || [];
    };

    this.getActor = function(id){
        return _.find(EofActor._list, function(actor){
            return actor.id == id;
        });
    };

    this.getStakeholders = function(){
        return this.Stakeholder._list || [];
    };

    this.getStakeholder = function(id){
        return _.find(EofStakeholder._list, function(actor){
            return actor.id == id;
        });
    };

    this.load = function () {
        return new Promise(function(resolve, reject) {
            return self.loadApi.then(function(response) {
                self.fromServer.initiator_form_active = response.initiator_form_active;
                self.fromServer.asset_form_active = response.asset_form_active;
                self.fromServer.software_form_active = response.software_form_active;
                self.fromServer.asset_ticket_creation = response.asset_ticket_creation;
                self.fromServer.software_ticket_creation = response.software_ticket_creation;
                self.fromServer.groups = response.groups;
                self.fromServer.active_stakeholder_id = response.active_stakeholder_id;
                self.fromServer.waiting_requests = response.waiting_requests;
                self.rollback();
                resolve(self);
            });
        });
    };

    this.loadActor = function(id) {
        return new Promise(function(resolve, reject) {
            return self.loadActorApi.then(function(response) {
                self.fromServer.active = response.active;
                self.rollback();
                self.Actor.prototype._clear();
                response.actors.each(function( actor ){
                    self.Actor.prototype._push(new self.Actor(actor));
                    self.Stakeholder.prototype._push(new self.Stakeholder(actor));
                });
                resolve(self);
            });
        });
    };

    this.loadStakeholder = function(id) {
        return new Promise(function(resolve){
            Promise.all([ApiCaller('GET', 'offboarding/software_form/actors'), ApiCaller('GET', 'offboarding/asset_form/actors')]).then((response)=>{
                self.secondaryStakeholder = {};
                self.rollback();
                var softwareFormActors = response[0].actors;
                var assetFormActors = response[1].actors;
                if(softwareFormActors.length > 1 && assetFormActors.length > 1 && (softwareFormActors[1].name === assetFormActors[1].name)) {
                    self.Stakeholder.prototype._push(new self.Stakeholder(softwareFormActors[1]));
                    var actors = self.getStakeholders();
                    self.secondaryStakeholder.name = actors[0].name;
                    self.secondaryStakeholder.id = actors[0].id;
                }
                resolve(self);
            });
        })
    };
}


function EofForm(actor){
    var _this = this;
    this.actor = actor;
    this.fields = [];
    this.fromServer = {
        fields: []
    };
    this.isLoaded = false;
    
    this.getURL = function(){
        return 'offboarding/initiator_form/actors/1';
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
            return field.action=='delete'
       });

       if(isAnyDeletion) return true;
        // Removed 'action', 'parent_id'

        var comp_map = function(x){
            return _.pick(x,EofForm.prototype.comp_fields);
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
    this.save = function (actorName) {
        return new Promise(function (resolve, reject) {
            if(!_this.hasDirtyAttributes()) {
                resolve(_this);
                return;
            }


            ApiCaller('PUT',_this.getURL(),{fields: cleanify(_this.fields), name: actorName},true).then(function (resp) {
                _this._feedValues( resp);
                resolve(resp);
            }).fail(reject);
        });

    };
}

function EofStakeholderForm(actor){
    var _this = this;
    this.actor = actor;
    this.fields = [];
    this.visibleInitiatorFields = [];
    this.fromServer = {
        fields: [],
        visibleInitiatorFields: []
    };
    this.isLoaded = false;
    this.software_statuses = []
    
    this.getURL = function(formType){
        return 'offboarding/'+formType+'_form/actors/'+this.actor.id;
    };

    this.rollback = function(){
        this.fields = this.fromServer.fields;
        this.visibleInitiatorFields = this.fromServer.visibleInitiatorFields;
        this.software_statuses = this.fromServer.software_statuses;
    };

    this._feedValues = function( res ){
        this.fromServer.fields = res.fields;
        this.fromServer.visibleInitiatorFields = res.visible_initiator_fields;
        this.fromServer.software_statuses = res.actor.software_statuses;
        this.actor = actor._feedValues(res.actor);
        this.rollback();
    };

    this.load = function(formType, reload){
        return new Promise(function(resolve, reject){
            if(_this.isLoaded && !reload){
                resolve(_this);
            }
            else{
                ApiCaller('GET',_this.getURL(formType)).then(function (resp) {
                    _this._feedValues( resp );
                    resolve(resp);
                }).fail(reject);
            }

        });
    };

    this.hasDirtyAttributes = function () {
       var isAnyDeletion =  _.some(this.fields,function(field){
            return field.action=='delete'
       });

       if(isAnyDeletion) return true;
        // Removed 'action', 'parent_id'

        var comp_map = function(x){
            return _.pick(x,EofStakeholderForm.prototype.comp_fields);
        };

        if (!_.isEqual(this.fromServer.fields.map(comp_map).sort(),this.fields.map(comp_map).sort())) {
            return true;
        }

        if (!_.isEqual(this.fromServer.visibleInitiatorFields.sort(),this.visibleInitiatorFields.sort())) {
            return true;
        }

        if(!_.isEqual(this.fromServer.software_statuses, this.software_statuses)) {
            return true;
        }
        return false;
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
    this.save = function (actorName, formType) {
        return new Promise(function (resolve, reject) {
            if(!_this.hasDirtyAttributes()) {
                resolve(_this);
                return;
            }


            ApiCaller('PUT',_this.getURL(formType),{
                fields: cleanify(_this.fields),
                name: actorName,
                software_statuses: _this.software_statuses
            },true).then(function (resp) {
                _this._feedValues( resp);
                resolve(resp);
            }).fail(reject);
        });

    };
}

EofForm.prototype.comp_fields = ['name', 'type', 'custom', 'editable', 'position',
    'deleted', 'required', 'visible', 'column_type_blob',
    'nodegroup_skip', 'validatable', 'builder', 'internal', 'field_class',
    'link', 'placeholder', 'id', 'account_id', 'form_id', 'column_name', 'label',
    'field_options', 'choices', 'fields', 'regex'];

EofStakeholderForm.prototype.comp_fields = ['name', 'type', 'custom', 'editable', 'position',
    'deleted', 'required', 'visible', 'column_type_blob',
    'nodegroup_skip', 'validatable', 'builder', 'internal', 'field_class',
    'link', 'placeholder', 'id', 'account_id', 'form_id', 'column_name', 'label',
    'field_options', 'choices', 'fields', 'regex'];


function getAssetFields() {
    var fieldIds = [ItilUtil.generateUniqueId(16,true)];
    return [
        {
            "label": I18n.t('js_translations.employee_offboarding.default_fields.asset_field.label'),
            "name":'cf_select_action_that_needs_to_be_taken_for_this_asset',
            "custom": true,
            "placeholder": "",
            "required": false,
            "editable": false,
            "field_options": {
                "visible_in_portal": "true",
                "content_name": "",
                "pdf": "true",
                "visible_in_public": false,
                "required_for_create": "false",
                "required_for_closure": "false",
                "bot_question": "",
                "isSection": "true",
                "section_info": [
                    {
                        "sectionFields":[fieldIds[0]],
                        "sectionChoices":[I18n.t('js_translations.employee_offboarding.default_fields.common_options.transfer')]
                    }
                ]
            },
            "visible": true,
            "required_for_closure": false,
            "id": null,
            "choices": [
                {
                    "value": I18n.t('js_translations.employee_offboarding.default_fields.asset_field.options.option_1'),
                    "dependent_ids": {},
                    "position": 1
                }, {
                    "value": I18n.t('js_translations.employee_offboarding.default_fields.common_options.transfer'),
                    "dependent_ids": {
                        "field": [fieldIds[0]]
                    },
                    "position": 2
                },
                {
                    "value": I18n.t('js_translations.employee_offboarding.default_fields.common_options.no_action'),
                    "dependent_ids": {},
                    "position": 3
                }],
                "action": "create",
                "type": 1003,
                "fields": [
                    {
                        "label": I18n.t('js_translations.employee_offboarding.default_fields.common_options.transfer_to'),
                        "name": "cf_transfer_ownership_to",
                        "custom": true,
                        "placeholder": "",
                        "required": true,
                        "editable": false,
                        "field_options": {
                            "visible_in_portal": "true",
                            "content_name": "",
                            "pdf": "true",
                            "visible_in_public": false,
                            "data_source": "5",
                            "conditions": {
                                "agent": [],
                                "requester": []
                            },
                            "same_as_agent": "true",
                            "required_for_create": "false",
                            "required_for_closure": "false",
                            "bot_question": ""
                        },
                        "visible": true,
                        "required_for_closure": false,
                        "id": fieldIds[0],
                        "choices": [],
                        "action": "edit",
                        "type": 501,
                        "fields": [],
                        "position": 0
                    }
                ],
                "position": 1,
                "parent_id": null
        }
    ];
}


function getSoftwareFields() {
    var fieldIds = [ItilUtil.generateUniqueId(16,true)];
    return [
        {
            "label": I18n.t('js_translations.employee_offboarding.default_fields.software_field.label'),
            "name": "cf_select_action_that_needs_to_be_taken_for_this_software",
            "custom": true,
            "placeholder": "",
            "required": false,
            "editable": false,
            "field_options": {
                "visible_in_portal": "true",
                "content_name": "",
                "pdf": "true",
                "visible_in_public": false,
                "required_for_create": "false",
                "required_for_closure": "false",
                "bot_question": "",
                "isSection": "true",
                "section_info": [
                    {
                        "sectionFields":[fieldIds[0]],
                        "sectionChoices":[I18n.t('js_translations.employee_offboarding.default_fields.common_options.transfer')]
                    }
                ]
            },
            "visible": true,
            "required_for_closure": false,
            "id": null,
            "choices": [
                {
                    "value": I18n.t('js_translations.employee_offboarding.default_fields.software_field.options.option_1'),
                    "dependent_ids": {},
                    "position": 1
                }, {
                    "value": I18n.t('js_translations.employee_offboarding.default_fields.common_options.transfer'),
                    "dependent_ids": {
                        "field": [fieldIds[0]]
                    },
                    "position": 2
                },
                {
                    "value": I18n.t('js_translations.employee_offboarding.default_fields.common_options.no_action'),
                    "dependent_ids": {},
                    "position": 3
                }],
                "action": "create",
                "type": 1003,
                "fields": [
                    {
                        "label": I18n.t('js_translations.employee_offboarding.default_fields.common_options.transfer_to'),
                        "name": "cf_transfer_ownership_to",
                        "custom": true,
                        "placeholder": "",
                        "required": true,
                        "editable": false,
                        "field_options": {
                            "visible_in_portal": "true",
                            "content_name": "",
                            "pdf": "true",
                            "visible_in_public": false,
                            "data_source": "5",
                            "conditions": {
                                "agent": [],
                                "requester": []
                            },
                            "same_as_agent": "true",
                            "required_for_create": "false",
                            "required_for_closure": "false",
                            "bot_question": ""
                        },
                        "visible": true,
                        "required_for_closure": false,
                        "id": fieldIds[0],
                        "choices": [],
                        "action": "edit",
                        "type": 501,
                        "fields": [],
                        "position": 0
                    }
                ],
                "position": 1,
                "parent_id": null
        }
    ]
}