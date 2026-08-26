var MarketplaceConstants = {
    MAX_FULL_PAGE_APPS: 3,
    MAX_CTI_GLOBAL_SIDEBAR_APPS: 1,
    MAX_CTI_MISSED_CALL_COUNT: 99,
    FULL_PAGE_APP_TIMEOUT: 5000,
    INTERCEPT_EVENT_TIMEOUT: 15000,
    INTERFACE_API_TIMEOUT: 15000,
    LOCAL_TESTING_ROUTER: 'http://localhost:10001/dprouter',
    DP_ROUTER_PATH: '/mkp/data-pipe.json',
    MAX_TOP_NAV_APPS: 1,
    FULL_PAGE_APP: 'full_page_app',
    CTI_GLOBAL_SIDEBAR: 'cti_global_sidebar',
    WORKSPACE_SELECTOR_LEFT_OFFSET: 8,
    MODAL_CONFIG: {
        confirmation: {
            title: I18n.t('js_translations.marketplace.confirm_default_title'),
            saveLabel: I18n.t('js_translations.marketplace.confirm_default_ok'),
            cancelLabel: I18n.t('js_translations.marketplace.confirm_default_cancel'),
            modalTimeout: 10000
        }
    },
    InstanceApiConfig:{
        max_height:700,
        min_height:100,
        max_height_percent:80
    },
    interfaceNameMap: {
        ticket: {
            defaultApps: ["skype", "g_translate", "makeNonBillable", "responsedue", "reverseNoteOrder", "retainReplyCCMails","commonEmailAddress","hideTicketEdit"],
            click: ["expandConversations", "openReply", "openNote", "addTask", "updateProperties", "expandTicketDescription"],
            toggleVisbility: {
                attachments: {
                    type: "direct",
                    fieldValue: "attachments-wrap",
                    required: false,
                    fieldParent: "conversations"
                },
                ticketDelete: {
                    type: "direct",
                    fieldValue: "ticket-delete-btn",
                    required: false
                },
                ticketNoteDelete: {
                    type: "direct",
                    fieldValue: "ticket-note-delete-btn",
                    required: false,
                    fieldParent: "conversations"
                },
                ticketNoteEdit: {
                    type: "direct",
                    fieldValue: "ticket-note-edit-btn",
                    required: false,
                    fieldParent: "conversations"
                },
                reply: {
                    type: "direct",
                    fieldValue: "submitReply",
                    required: false,
                    cc: "add_cc_btn",
                    bcc: "add_bcc_btn"
                },
                forward: {
                    type: "direct",
                    fieldValue: "submitForward",
                    required: false,
                    cc: "add_cc_btn",
                    bcc: "add_bcc_btn"
                },
                dueDateEdit: {
                    type: "direct",
                    fieldValue: "dueDateEdit",
                    required: false
                },
                source: {
                    type: "parent",
                    fieldValue: "source",
                    required: false
                },
                urgency: {
                    type: "parent",
                    fieldValue: "urgency",
                    required: false
                },
                impact: {
                    type: "parent",
                    fieldValue: "impact",
                    required: false
                },
                status: {
                    type: "parent",
                    fieldValue: "status",
                    required: false
                },
                priority: {
                    type: "parent",
                    fieldValue: "priority",
                    required: false
                },
                type: {
                    type: "parent",
                    fieldValue: "ticket_type",
                    required: false
                },
                agent: {
                    type: "parent",
                    fieldValue: "responder_id",
                    required: true
                },
                department: {
                    type: "parent",
                    fieldValue: "department_id",
                    required: true
                },
                note: {
                    type: "direct",
                    fieldValue: "notes",
                    required: false
                },
                category: {
                    type: "parent",
                    fieldValue: "category",
                    required: false
                },
                group: {
                    type: "parent",
                    fieldValue: "group_id",
                    required: false
                },
                ticketEdit: {
                    type: "direct",
                    fieldValue: "editTicket",
                    required: false
                },
                ticketClose: {
                  type: "direct",
                  fieldValue: "closeTicket",
                  required: false
                },
                conversationSendStatus: {
                  type: "options",
                  fieldValue: "conversation-send-status",
                  required: false
                }
            },
            toggleAccessibility: {
                source: {
                    type: "direct",
                    fieldValue: "source",
                    required: false
                },
                status: {
                    type: "direct",
                    fieldValue: "status",
                    required: false
                },
                priority: {
                    type: "direct",
                    fieldValue: "priority",
                    required: false
                },
                urgency: {
                    type: "direct",
                    fieldValue: "urgency",
                    required: false
                },
                impact: {
                    type: "direct",
                    fieldValue: "impact",
                    required: false
                },
                type: {
                    type: "direct",
                    fieldValue: "ticket_type",
                    required: false
                },
                agent: {
                    type: "direct",
                    fieldValue: "responder_id",
                    required: false
                },
                department: {
                    type: "direct",
                    fieldValue: "department_id",
                    required: false
                },
                group: {
                    type: "direct",
                    fieldValue: "group_id",
                    required: false
                },
                category: {
                    type: "direct",
                    fieldValue: "category",
                    required: false
                },
                ticketEdit: {
                    type: "direct",
                    fieldValue: "editTicket",
                    required: false
                },
                reply: {
                    type: "direct",
                    fieldValue: "submitReply",
                    required: false,
                    from: "from_email"
                },
                forward: {
                    type: "direct",
                    fieldValue: "submitForward",
                    required: false,
                    from: "from_email"
                }
            },
            setValue: {
                source: {
                    handler: "setDropdownValue",
                    fieldValue: "source"
                },
                status: {
                    handler: "setDropdownValue",
                    fieldValue: "status"
                },
                priority: {
                    handler: "setDropdownValue",
                    fieldValue: "priority"
                },
                type: {
                    handler: "setDropdownValue",
                    fieldValue: "ticket_type"
                },
                agent: {
                    handler: "setDropdownValue",
                    fieldValue: "responder_id"
                },
                department: {
                    handler: "setDropdownValue",
                    fieldValue: "department_id"
                },
                group: {
                    handler: "setDropdownValue",
                    fieldValue: "group_id"
                },
                noteType: {
                    handler: "setChecboxValue",
                    fieldValue: "noteType",
                    boolValue: "'#{value}'=='private'"
                },
                category: {
                    handler: "setDropdownValue",
                    fieldValue: "category",
                },
                subCategory: {
                    handler: "setDropdownValue",
                    fieldValue: "sub_category"
                },
                item: {
                    handler: "setDropdownValue",
                    fieldValue: "item_category"
                },
                reply: {
                    handler: "setEmailFieldValues",
                    fieldValue: "submitReply",
                    cc: "cc_emails",
                    bcc: "bcc_emails",
                    from: "from_email"
                },
                forward: {
                    handler: "setEmailFieldValues",
                    fieldValue: "submitForward",
                    cc: "cc_emails",
                    bcc: "bcc_emails",
                    from: "from_email",
                    to: "to_emails"
                },
                addNote: {
                    handler: "setEmailFieldValues",
                    fieldValue: "submitNote",
                    to: "to_emails"
                },
                editor: {
                    handler: "setConvoEditorValue"
                }
            },
            setOptions: {
                source: {
                    handler: "setDefaultFieldOptions",
                    fieldValue: "source",
                },
                status: {
                    handler: "setDefaultFieldOptions",
                    fieldValue: "status"
                },
                priority: {
                    handler: "setDefaultFieldOptions",
                    fieldValue: "priority"
                },
                type: {
                    handler: "setDefaultFieldOptions",
                    fieldValue: "ticket_type"
                },
                urgency: {
                    handler: "setDefaultFieldOptions",
                    fieldValue: "urgency"
                },
                impact: {
                    handler: "setDefaultFieldOptions",
                    fieldValue: "impact"
                },
                agent: {
                    handler: "setDefaultFieldOptions",
                    fieldValue: "responder_id"
                },
                department: {
                    handler: "setDefaultFieldOptions",
                    fieldValue: "department_id"
                },
                group: {
                    handler: "setDefaultFieldOptions",
                    fieldValue: "group_id"
                }
            }
        },
        newTicket: {
            defaultApps: [],
            click: [],
            toggleVisbility: {
                status: {
                    type: "parent",
                    fieldValue: "status",
                    required: false
                },
                priority: {
                    type: "parent",
                    fieldValue: "priority",
                    required: false
                },
                agent: {
                    type: "parent",
                    fieldValue: "responder_id",
                    required: true
                },
                urgency: {
                    type: "parent",
                    fieldValue: "urgency",
                    required: false
                },
                impact: {
                    type: "parent",
                    fieldValue: "impact",
                    required: false
                },
                department: {
                    type: "parent",
                    fieldValue: "department_id",
                    required: true
                },
                category: {
                    type: "parent",
                    fieldValue: "category",
                    required: false
                },
                group: {
                    type: "parent",
                    fieldValue: "group_id",
                    required: false
                },
                ticketCreateOption: {
                  type: "options",
                  fieldValue: "ticket-save-options",
                  required: false
                },
                associateAsset: {
                    type: "parent",
                    fieldValue: "associate-asset-btn",
                    required: false
                }
            },
            toggleAccessibility: {
                status: {
                    type: "direct",
                    fieldValue: "status",
                    required: false
                },
                priority: {
                    type: "direct",
                    fieldValue: "priority",
                    required: false
                },
                urgency: {
                    type: "direct",
                    fieldValue: "urgency",
                    required: false
                },
                impact: {
                    type: "direct",
                    fieldValue: "impact",
                    required: false
                },
                agent: {
                    type: "direct",
                    fieldValue: "responder_id",
                    required: false
                },
                department: {
                    type: "direct",
                    fieldValue: "department_id",
                    required: false
                },
                group: {
                    type: "direct",
                    fieldValue: "group_id",
                    required: false
                },
                category: {
                    type: "direct",
                    fieldValue: "category",
                    required: false
                },
                requester:{
                    type: "direct",
                    fieldValue: "email",
                    required: true
                },
                addRequester:{
                    type: "direct",
                    fieldValue: "add-requester",
                    required: true
                } 
            },
            setValue: {
                status: {
                    handler: "setDropdownValue",
                    fieldValue: "status"
                },
                priority: {
                    handler: "setDropdownValue",
                    fieldValue: "priority"
                },
                agent: {
                    handler: "setDropdownValue",
                    fieldValue: "responder_id"
                },
                department: {
                    handler: "setDropdownValue",
                    fieldValue: "department_id"
                },
                group: {
                    handler: "setDropdownValue",
                    fieldValue: "group_id"
                },
                category: {
                    handler: "setDropdownValue",
                    fieldValue: "category",
                },
                subCategory: {
                    handler: "setDropdownValue",
                    fieldValue: "sub_category"
                },
                item: {
                    handler: "setDropdownValue",
                    fieldValue: "item_category"
                },
                requester: {
                  handler: "setTextValue",
                  fieldValue: "email"
                },
                associateAsset: {
                    handler: "setTextValue",
                    fieldValue: "associate-asset"
                }
            },
            setOptions: {
                source: {
                    handler: "setDefaultFieldOptions",
                    fieldValue: "source"
                },
                status: {
                    handler: "setDefaultFieldOptions",
                    fieldValue: "status"
                },
                priority: {
                    handler: "setDefaultFieldOptions",
                    fieldValue: "priority"
                },
                urgency: {
                    handler: "setDefaultFieldOptions",
                    fieldValue: "urgency"
                },
                impact: {
                    handler: "setDefaultFieldOptions",
                    fieldValue: "impact"
                },
                agent: {
                    handler: "setDefaultFieldOptions",
                    fieldValue: "responder_id"
                },
                department: {
                    handler: "setDefaultFieldOptions",
                    fieldValue: "department_id"
                },
                group: {
                    handler: "setDefaultFieldOptions",
                    fieldValue: "group_id"
                }
            }
        },
        change: {
            toggleVisbility: {
                planningFields: {
                    handler: "togglePlanningFields",
                    fieldValue: ""
                },
                defaultFields: {
                    handler: "toggleDefaultFields",
                    fieldValue: ""
                },
                status: {
                    handler: "toggleFieldVisibility",
                    fieldValue: "status"
                },
                risk: {
                    handler: "toggleFieldVisibility",
                    fieldValue: "risk"
                },
                priority: {
                    handler: "toggleFieldVisibility",
                    fieldValue: "priority"
                },
                agent: {
                    handler: "toggleFieldVisibility",
                    fieldValue: "owner_id"
                },
                type: {
                    handler: "toggleFieldVisibility",
                    fieldValue: "change_type"
                },
                impact: {
                    handler: "toggleFieldVisibility",
                    fieldValue: "impact"
                },
                department: {
                    handler: "toggleFieldVisibility",
                    fieldValue: "department_id"
                },
                category: {
                    handler: "toggleFieldVisibility",
                    fieldValue: "category"
                },
                group: {
                    handler: "toggleFieldVisibility",
                    fieldValue: "group_id"
                },
                plannedStartDate: {
                    handler: "toggleFieldVisibility",
                    fieldValue: "planned_start_date"
                },
                plannedEndDate: {
                    handler: "toggleFieldVisibility",
                    fieldValue: "planned_end_date"
                }
            },
            toggleAccessibility: {
                planningFields: {
                    handler: "togglePlanningFieldsAccess",
                    fieldValue: ""
                },
                status: {
                    handler: "toggleFieldAccessibility",
                    fieldValue: "status"
                },
                risk: {
                    handler: "toggleFieldAccessibility",
                    fieldValue: "risk"
                },
                priority: {
                    handler: "toggleFieldAccessibility",
                    fieldValue: "priority"
                },
                agent: {
                    handler: "toggleFieldAccessibility",
                    fieldValue: "owner_id"
                },
                type: {
                    handler: "toggleFieldAccessibility",
                    fieldValue: "change_type"
                },
                impact: {
                    handler: "toggleFieldAccessibility",
                    fieldValue: "impact"
                },
                department: {
                    handler: "toggleFieldAccessibility",
                    fieldValue: "department_id"
                },
                category: {
                    handler: "toggleFieldAccessibility",
                    fieldValue: "category"
                },
                group: {
                    handler: "toggleFieldAccessibility",
                    fieldValue: "group_id"
                },
                plannedStartDate: {
                    handler: "toggleFieldAccessibility",
                    fieldValue: "planned_start_date"
                },
                plannedEndDate: {
                    handler: "toggleFieldAccessibility",
                    fieldValue: "planned_end_date"
                }
            },
            setValue: {
                type: {
                    handler: "setDropdownValue",
                    fieldValue: "change_type"
                },
                status: {
                    handler: "setDropdownValue",
                    fieldValue: "status"
                },
                priority: {
                    handler: "setDropdownValue",
                    fieldValue: "priority"
                },
                impact: {
                    handler: "setDropdownValue",
                    fieldValue: "impact"
                },
                risk: {
                    handler: "setDropdownValue",
                    fieldValue: "risk"
                },
                group: {
                    handler: "setDropdownValue",
                    fieldValue: "group_id"
                },
                agent: {
                    handler: "setDropdownValue",
                    fieldValue: "owner_id"
                },
                department: {
                    handler: "setDropdownValue",
                    fieldValue: "department_id"
                },
                plannedStartDate: {
                    handler: "setDateTimeValue",
                    fieldValue: "planned_start_date"
                },
                plannedEndDate: {
                    handler: "setDateTimeValue",
                    fieldValue: "planned_end_date"
                },
                category: {
                    handler: "setDropdownValue",
                    fieldValue: "category",
                },
                subCategory: {
                    handler: "setDropdownValue",
                    fieldValue: "sub_category"
                },
                item: {
                    handler: "setDropdownValue",
                    fieldValue: "item_category"
                }
            }
        },
        newChange: {
            toggleVisbility: {
                planningFields: {
                    handler: "toggleDirectFieldVisibility",
                    fieldValue: "new_planning_section"
                },
                status: {
                    handler: "toggleFieldVisibility",
                    fieldValue: "status"
                },
                risk: {
                    handler: "toggleFieldVisibility",
                    fieldValue: "risk"
                },
                priority: {
                    handler: "toggleFieldVisibility",
                    fieldValue: "priority"
                },
                agent: {
                    handler: "toggleFieldVisibility",
                    fieldValue: "owner_id"
                },
                type: {
                    handler: "toggleFieldVisibility",
                    fieldValue: "change_type"
                },
                impact: {
                    handler: "toggleFieldVisibility",
                    fieldValue: "impact"
                },
                department: {
                    handler: "toggleFieldVisibility",
                    fieldValue: "department_id"
                },
                category: {
                    handler: "toggleFieldVisibility",
                    fieldValue: "category"
                },
                group: {
                    handler: "toggleFieldVisibility",
                    fieldValue: "group_id"
                },
                plannedStartDate: {
                    handler: "toggleFieldVisibility",
                    fieldValue: "planned_start_date"
                },
                plannedEndDate: {
                    handler: "toggleFieldVisibility",
                    fieldValue: "planned_end_date"
                }
            },
            toggleAccessibility: {
                planningFields: {
                    handler: "toggleDirectFieldAccessibility",
                    fieldValue: "new_planning_section"
                },
                status: {
                    handler: "toggleFieldAccessibility",
                    fieldValue: "status"
                },
                risk: {
                    handler: "toggleFieldAccessibility",
                    fieldValue: "risk"
                },
                priority: {
                    handler: "toggleFieldAccessibility",
                    fieldValue: "priority"
                },
                agent: {
                    handler: "toggleFieldAccessibility",
                    fieldValue: "owner_id"
                },
                type: {
                    handler: "toggleFieldAccessibility",
                    fieldValue: "change_type"
                },
                impact: {
                    handler: "toggleFieldAccessibility",
                    fieldValue: "impact"
                },
                department: {
                    handler: "toggleFieldAccessibility",
                    fieldValue: "department_id"
                },
                category: {
                    handler: "toggleFieldAccessibility",
                    fieldValue: "category"
                },
                group: {
                    handler: "toggleFieldAccessibility",
                    fieldValue: "group_id"
                },
                plannedStartDate: {
                    handler: "toggleFieldAccessibility",
                    fieldValue: "planned_start_date"
                },
                plannedEndDate: {
                    handler: "toggleFieldAccessibility",
                    fieldValue: "planned_end_date"
                }
            },
            setValue: {
                type: {
                    handler: "setDropdownValue",
                    fieldValue: "change_type"
                },
                status: {
                    handler: "setDropdownValue",
                    fieldValue: "status"
                },
                priority: {
                    handler: "setDropdownValue",
                    fieldValue: "priority"
                },
                impact: {
                    handler: "setDropdownValue",
                    fieldValue: "impact"
                },
                risk: {
                    handler: "setDropdownValue",
                    fieldValue: "risk"
                },
                group: {
                    handler: "setDropdownValue",
                    fieldValue: "group_id"
                },
                agent: {
                    handler: "setDropdownValue",
                    fieldValue: "owner_id"
                },
                department: {
                    handler: "setDropdownValue",
                    fieldValue: "department_id"
                },
                plannedStartDate: {
                    handler: "setDateTimeValue",
                    fieldValue: "planned_start_date"
                },
                plannedEndDate: {
                    handler: "setDateTimeValue",
                    fieldValue: "planned_end_date"
                },
                category: {
                    handler: "setDropdownValue",
                    fieldValue: "category",
                },
                subCategory: {
                    handler: "setDropdownValue",
                    fieldValue: "sub_category"
                },
                item: {
                    handler: "setDropdownValue",
                    fieldValue: "item_category"
                }
            }
        },
        newServiceRequest: {
            toggleAccessibility: {
                requester:{
                    handler: "toggleFieldAccessibility",
                    fieldValue: "requester-email",
                    defaultField: true
                },
                requestedFor:{
                    handler: "toggleFieldAccessibility",
                    fieldValue: "requested-for-email",
                    defaultField: true
                },
                requestForSomeone: {
                    handler: "toggleFieldAccessibility",
                    fieldValue: "request-for-someone",
                    defaultField: true
                }
            },
            setValue: {
                requester:{
                    handler: "setTextValue",
                    fieldValue: "requester-email"
                },
                requestedFor:{
                    handler: "setTextValue",
                    fieldValue: "requested-for-email"
                },
                requestForSomeone: {
                    handler: "setChecboxValue",
                    fieldValue: "request-for-someone"
                }
            }
        },
        asset: {
            toggleVisbility: {
                impact: {
                    handler: "toggleFieldVisibility",
                    fieldValue: "impact"
                },
                assetstate: {
                    handler: "toggleFieldVisibility",
                    fieldValue: "asset_state"
                },
                usagetype: {
                    handler: "toggleFieldVisibility",
                    fieldValue: "usage_type"
                },
                location: {
                    handler: "toggleFieldVisibility",
                    fieldValue: "location"
                },
                department: {
                    handler: "toggleFieldVisibility",
                    fieldValue: "department"
                },
                usedby: {
                    handler: "toggleFieldVisibility",
                    fieldValue: "used_by"
                },
                managedbygroup: {
                    handler: "toggleFieldVisibility",
                    fieldValue: "managed_by_group"
                },
                managedby: {
                    handler: "toggleFieldVisibility",
                    fieldValue: "managed_by"
                },
                assignedon: {
                    handler: "toggleFieldVisibility",
                    fieldValue: "assigned_on"
                },
                endoflife: {
                    handler: "toggleFieldVisibility",
                    fieldValue: "end_of_life"
                },
                update: {
                    handler: "toggleFieldVisibility",
                    fieldValue: "asset_update"
                }

            }
        },
        global: {
            cti: {
                setVisibility: {
                    softphone: {
                        handler: "setCtiElementVisibility",
                        elementName: "cti_widget_content"
                    },
                    missedCall: {
                        handler: "toggleMissedCall",
                        elementName: "cti-missed-call-count"
                    }
                }
            }
        }
    },
    eventNameMap: {
        ticket: {
            reply: 'ticket.replyClick',
            forward: 'ticket.forwardClick',
            notes: 'ticket.notesClick',
            nextClicked: 'ticket.nextTicketClick',
            previousClicked: 'ticket.previousTicketClick',
            closeTicket: 'ticket.closeTicketClick',
            submitReply: 'ticket.submitClick',
            submitNote: 'ticket.submitClick',
            submitForward: 'ticket.submitClick',
            source: 'ticket.sourceChanged',
            status: 'ticket.statusChanged',
            priority: 'ticket.priorityChanged',
            group_id: 'ticket.groupChanged',
            responder_id: 'ticket.agentChanged',
            ticket_type: 'ticket.typeChanged',
            urgency: 'ticket.urgencyChanged',
            impact: 'ticket.impactChanged',
            department_id: 'ticket.departmentChanged',
            category: 'ticket.categoryChanged',
            subCategory: 'ticket.subCategoryChanged',
            item: 'ticket.itemChanged',
            propertiesUpdated: 'ticket.propertiesUpdated',
            assetAssociated: 'ticket.assetAssociated',
            problemAssociated: 'ticket.problemAssociated',
            changeAssociated: 'ticket.changeAssociated',
            taskAdded: 'ticket.taskAdded',
            childticketAssociated: 'ticket.childticketAssociated',
            propertiesLoaded: 'ticket.propertiesLoaded',
            timerStart: 'ticket.startTimer',
            timerStop: 'ticket.stopTimer',
            timerUpdate: 'ticket.updateTimer',
            timerDelete: 'ticket.deleteTimer',
            mkpCustomFields: 'ticket.customFieldChanged',
            mkpModalClose: 'ticket.mkpModalClosed'
        },
        change: {
            submitNote: "change.submitNote",
            status: 'change.statusChanged',
            priority: 'change.priorityChanged',
            change_type: 'change.typeChanged',
            group_id: 'change.groupChanged',
            owner_id: 'change.agentChanged',
            risk: 'change.riskChanged',
            impact: 'change.impactChanged',
            department_id: 'change.departmentChanged',
            category: 'change.categoryChanged',
            subCategory: 'change.subCategoryChanged',
            item: 'change.itemChanged',
            planned_start_date: 'change.plannedStartDateChanged',
            planned_end_date: 'change.plannedEndDateChanged',
            propertiesUpdated: 'change.propertiesUpdated',
            timerStart: 'change.startTimer',
            timerStop: 'change.stopTimer',
            timerUpdate: 'change.updateTimer',
            timerDelete: 'change.deleteTimer',
            mkpCustomFields: 'change.customFieldChanged'
        },
        newTicket: {
            status: 'ticket.statusChanged',
            priority: 'ticket.priorityChanged',
            group_id: 'ticket.groupChanged',
            responder_id: 'ticket.agentChanged',
            requesterId: 'ticket.requesterChanged',
            subject: 'ticket.subjectChanged',
            urgency: 'ticket.urgencyChanged',
            impact: 'ticket.impactChanged',
            department_id: 'ticket.departmentChanged',
            category: 'ticket.categoryChanged',
            subCategory: 'ticket.subCategoryChanged',
            item: 'ticket.itemChanged',
            mkpCustomFields: 'ticket.customFieldChanged',
            mkpModalClose: 'ticket.mkpModalClosed',
            requesterEmailFilled: 'ticket.requesterEmailFilled'
        },
        newChange: {
            status: 'change.statusChanged',
            priority: 'change.priorityChanged',
            change_type: 'change.typeChanged',
            group_id: 'change.groupChanged',
            risk: 'change.riskChanged',
            impact: 'change.impactChanged',
            owner_id: 'change.agentChanged',
            category: 'change.categoryChanged',
            subCategory: 'change.subCategoryChanged',
            department_id: 'change.departmentChanged',
            item: 'change.itemChanged',
            planned_start_date: 'change.plannedStartDateChanged',
            planned_end_date: 'change.plannedEndDateChanged',
            mkpCustomFields: 'change.customFieldChanged',
            workspace_id: 'change.workspaceChanged'
            
        },
        newServiceRequest: {
            mkpModalClose: 'serviceRequest.mkpModalClosed'
        },
        ctiGlobalSidebar: {
            triggerDialer: 'cti.triggerDialer',
            mkpModalClose: 'cti.mkpModalClosed'
        }
    },
    eventList: {
        ticket: [
            'reply',
            'forward',
            'notes',
            'nextClicked',
            'previousClicked',
            'closeTicket',
            'submitReply',
            'submitNote',
            'submitForward',
            'source',
            'status',
            'priority',
            'group_id',
            'urgency',
            'impact',
            'department_id',
            'category',
            'subCategory',
            'item',
            'responder_id',
            'ticket_type',
            'propertiesUpdated',
            'assetAssociated',
            'problemAssociated',
            'changeAssociated',
            'taskAdded',
            'childticketAssociated',
            'propertiesLoaded',
            "timerStart",
            "timerStop",
            "timerUpdate",
            "timerDelete",
            "mkpCustomFields",
            "mkpModalClose"
        ],
        change: [
            'submitNote',
            'status',
            'priority',
            'change_type',
            'group_id',
            'owner_id',
            'risk',
            'impact',
            'category',
            'subCategory',
            'item',
            'department_id',
            'planned_start_date',
            'planned_end_date',
            'propertiesUpdated',
            'timerStart',
            "timerStop",
            "timerUpdate",
            "timerDelete",
            "mkpCustomFields"
        ],
        newTicket: [
            'status',
            'priority',
            'group_id',
            'urgency',
            'impact',
            'department_id',
            'category',
            'subCategory',
            'item',
            'responder_id',
            'requesterId',
            'subject',
            "mkpCustomFields",
            "mkpModalClose",
            "requesterEmailFilled"
        ],
        newChange: [
            'status',
            'priority',
            'change_type',
            'group_id',
            'owner_id',
            'risk',
            'impact',
            'category',
            'subCategory',
            'item',
            'department_id',
            'planned_start_date',
            'planned_end_date',
            "mkpCustomFields",
            "workspace_id"
        ],
        newServiceRequest: [
            "mkpModalClose"
        ]
    },
    DEFAULT_APPS: [
        "Google Translate",
        "Non-Billable",
        "First Response",
        "Skype"
    ],
    BACKGROUND_LOCATIONS: [
        "ticket_background",
        "new_ticket_background",
        "change_background",
        "new_change_background",
        "asset_background",
        "new_service_request_background"
    ],
    GLOBAL_PLACEHOLDERS: [
        "full_page_app",
        "cti_global_sidebar"
    ],
    SANDBOX_TOP_NAVIGATION_ALLOWED_APPS: ['Amazon Connect CTI'],
    CUSTOM_IPARAM: 'custom_iparam',
    LOCATIONS_WITH_VIEW_PORT: [ 'ticket_sidebar', 'ticket_requester_info', 'new_ticket_sidebar', 'contact_sidebar', 'change_sidebar', 'new_change_sidebar', 'asset_sidebar', 'new_service_request_sidebar', 'full_page_app' ],
    LOCATIONS: {
        'ticket': ['ticket_sidebar', 'ticket_background', 'ticket_top_navigation', 'ticket_requester_info', 'ticket_conversation_editor'],
        'newTicket': ['new_ticket_sidebar', 'new_ticket_background', 'new_ticket_description_editor'],
        'contact': ['contact_sidebar'],
        'change': ['change_sidebar', 'change_background'],
        'newChange': ['new_change_sidebar', 'new_change_background'],
        'custom_iparam': ['custom_iparam'],
        'asset': ['asset_sidebar', 'asset_top_navigation', 'asset_background'],
        'newServiceRequest': ['new_service_request_sidebar','new_service_request_background'],
        'fullPageApp': ['full_page_app'],
        'ctiGlobalSidebar': ['cti_global_sidebar']
    },
    APP_PLACEHOLDER_CATEGORIES: {
        accountLevelAppPlaceholder: ['contact_sidebar'],
        accountAndWorkspaceLevelAppPlaceholder: ['asset_sidebar', 'asset_top_navigation', 'asset_background']
    }
}