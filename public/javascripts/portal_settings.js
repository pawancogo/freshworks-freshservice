/**
 * Portal settings page util to show client selection results & summary pane
 */
window.PortalSettings = window.PortalSettings || {};

(function () {
    "use strict";
    PortalSettings = {
        STATES: {
          0: 'EXISTING',
          1: 'ADDED',
          2: 'REMOVED'  
        },
        portalClientsMap: [],
        mspClientId: null,
        loggedInPortal: null,
        currentPortalInfo: null,
        formSelector: '#ProductForm',
        autocompleteFieldId: 'client_autocomplete',
        addClientBtnSelector: '#client-add',
        clientSelectFieldSelector: '#client_form_field',
        clientSelectResultContainer: '#client_result_container',
        initialize: function(clients) {
            this.initializeClientSelectionEvents();
            if(clients && clients.length > 0) {
                this.portalClientsMap = clients.map(function(client) {
                    client.originalState = client.state = PortalSettings.STATES[0];
                    PortalSettings.disableMSPClient(client);
                    return client;
                });
                PortalSettings.resetUIState();
                PortalSettings.refreshClientsList();
            }

            /**
             * In existing, form submit is manually triggered in few cases. 
             * With this change, all the manual triggers are replaced with portal.submit event
             * and the form submit is handled in a single place.
             */
            jQuery(this.formSelector).on('portal.submit', function(){
                if(!jQuery(PortalSettings.formSelector).valid()) {
                    return;
                }
                PortalSettings.createPortalImpact();
                if(PortalSettings.hasClientImpacts()) {
                    PortalSettings.showSliderDialog(this);
                    return;
                }
                this.submit();
            });
        },
        initializeClientSelectionEvents: function() {
            this.addClientEventHandler(); // register an event for the add button part of client selector field
            this.clientsListEventHandler();
            this.overrideFormErrorHandler();
        },
        addClientEventHandler: function() {
            jQuery(this.formSelector).on('click', this.addClientBtnSelector, function(event){
                const clientSelect2 = jQuery('#' + PortalSettings.autocompleteFieldId);
                const newClientsSelected = clientSelect2.select2('data');
                // Basically the clients chose in autocomplete are temporary until the add button is clicked.
                // On click add, the selected clients has to insert into actual form
                PortalSettings.add(newClientsSelected);
                PortalSettings.updateFormSelectValues();
                PortalSettings.resetUIState();
                PortalSettings.refreshClientsList();
                clientSelect2.select2('val', null);
                return null;
            });
        },
        /**
         * This override the error label placement for client autocomplete control, as it is a custom control
         */
        overrideFormErrorHandler: function() {
            const portalForm = jQuery(this.formSelector).validate(); // this returns the validator reference as it already registered globally
            if(portalForm) {
                jQuery.extend(portalForm.settings, {
                    ignore: ":not(" + PortalSettings.clientSelectFieldSelector + "):hidden"
                });
            }
        },
        updateFormSelectValues: function(clients) {
            const clientFormField = jQuery(this.clientSelectFieldSelector);
            if(!clientFormField) {
                return;
            }
            clientFormField.empty();
            this.portalClientsMap.forEach(client => {
                if(client.state !== PortalSettings.STATES[2]) {
                    clientFormField.append(`<option value="${client.id}" selected>${client.id}</option>`);
                }
            });
            if(this.portalClientsMap.length === 0) {
                clientFormField.append(`<option value=""></option>`);
            }
            jQuery(this.formSelector).validate().element(clientFormField);
        },
        refreshClientsList: function() {
            const template = HBSUtils.getTemplate('portals/client_portal_map_list')({
                clients: PortalSettings.portalClientsMap
            });
            jQuery(PortalSettings.clientSelectResultContainer).html(template);
        },
        clientsListEventHandler: function() {
            jQuery(this.formSelector).on('click', '.portal-setting-client-list .client-icon-remove', function(event, el) {
                const clientId = event.currentTarget.dataset && event.currentTarget.dataset.id;

                const client = PortalSettings.portalClientsMap.find(function(portalClient){
                    return +portalClient.id === +(clientId);
                });

                if(!client || client.disabled) {
                    return;
                }
                
                // While removing a client, if it is already mapped to the current portal
                // show a confirmation dialog to the user
                if(
                    client && 
                    client.portal &&
                    PortalSettings.currentPortalInfo && 
                    +client.portal.id === +PortalSettings.currentPortalInfo.id
                ) {
                    PortalSettings.showConfirmationOnRemove(client);
                    return;
                }
                // else continue remove
                PortalSettings.onRemove(client);
            });
        },
        add: function(clients) {
            if(clients && clients.length > 0) {
                clients.forEach(client => {
                     const existingClient = this.portalClientsMap.find(function(existingClient){
                         return +existingClient.id === +client.id;
                     });
                     if(existingClient) {
                        // On selecting a client, set the client's state based on its presence in the map and its portal status:
                        // - 'Existing': Client is in the map and already associated with the portal.
                        // - 'Added': Client is in the map but not yet associated with the portal.
                         const state = existingClient.originalState === PortalSettings.STATES[0] ? 
                             PortalSettings.STATES[0] : PortalSettings.STATES[1];
                         existingClient.state = state;
                         PortalSettings.disableMSPClient(existingClient);
                     } else {
                         client.state =  PortalSettings.STATES[1];
                         this.portalClientsMap.push(client);
                     }
                });
            }
        },
        onRemove: function(client) {
            if(client.originalState === PortalSettings.STATES[0]) {
                client.state = PortalSettings.STATES[2];
            } else {
                PortalSettings.portalClientsMap = PortalSettings.portalClientsMap.filter(function(existingClient) {
                    return +existingClient.id !== +client.id;
                });
            }
            PortalSettings.updateFormSelectValues();
            PortalSettings.resetUIState();
            PortalSettings.refreshClientsList();
        },
        clear: function() {
            this.portalClientsMap = [];
        },
        showConfirmationOnRemove: function(client) {
            const modalTitle = I18n.t('js_translations.portal_settings.remove_client_from_portal');
            ItilUtil.createConfirmModal({
                title: modalTitle,
                submitClass: 'btn btn-primary',
                classes: 'portal-client-remove-modal',
                content: '<p>' + I18n.t('js_translations.portal_settings.remove_client_from_portal_desc', { client_name: client.name }) + '</p>',
                confirmCallback: function() {
                    PortalSettings.onRemove(client);
                },
                backdrop: 'static',
                rel: 'freshdialog',
                submit_label: I18n.t('js_translations.proceed'),
                close_label: I18n.t('js_translations.cancel')
            });
        },
        disableMSPClient: function(client) {
            if(!client) {
                return;
            }
            // Disabled mode if client is MSPClient
            if(+client.id === +PortalSettings.mspClientId && client.originalState === PortalSettings.STATES[0]) {
                client.disabled = true;
                PortalSettings.setTooltip(client);
            }
        },
        /**
         * Disable the last mapped client in the list only in edit mode
         */
        resetUIState: function() {
            if(PortalSettings.currentPortalInfo && PortalSettings.currentPortalInfo.id) {
                const mappedClients = PortalSettings.portalClientsMap.filter(function(client) {
                    return client.state !== PortalSettings.STATES[2]
                });
                if(mappedClients.length === 1) {
                    mappedClients[0].disabled = true;
                    PortalSettings.setTooltip(mappedClients[0]);
                } else if(mappedClients.length > 1) {
                    mappedClients.forEach(function(client) {
                        client.disabled = client.id === PortalSettings.mspClientId && client.originalState === PortalSettings.STATES[0];
                        PortalSettings.setTooltip(client);
                    });
                }
            }
        },
        setTooltip: function(client) {
            client.tooltip_text = I18n.t('js_translations.portal_settings.remove_client_error_tooltip');
        },
        // impact slider methods
        showSliderDialog: function(form) {
            const template = HBSUtils.getTemplate('portals/portal_impact_slider')({
                clients: PortalSettings.portalClientsMap,
                currentPortal: PortalSettings.currentPortalInfo
            });
            // TODO [CLEANUP_CLASSIC_UI]: Remove width-970 class from rel="freshdialog" below 
            ItilUtil.createConfirmModal({
                title: I18n.t('js_translations.portal_settings.review_impacts_helptext'),
                submitClass: 'btn btn-primary',
                classes: 'side-modal width-970 slider-large portal-slider-modal',
                content: template,
                confirmCallback: function() {
                    form.submit();
                },
                backdrop: 'static',
                rel: 'freshdialog',
                submit_label: PortalSettings.currentPortalInfo && PortalSettings.currentPortalInfo.id ? 
                    I18n.t('js_translations.update_portal') : I18n.t('js_translations.add_portal'),
                close_label: I18n.t('js_translations.cancel')
            });
            ItilUtil.handleEllipsis('#portal-mapping-slider');
        },
        createPortalImpact: function() {
            const portalClients = PortalSettings.portalClientsMap;
            if(portalClients && portalClients.length > 0) {
                portalClients.forEach(function(portalClient){
                    const impactMessages = [];
                    // Possible portal change for a client scenarios:
                    // 1. Client's Portal Change: Move client from Another Portal to Current Portal
                    //      Ex: From Portal B to current Portal
                    //      Impact:
                    //          1. Users will be logged out immediately from the existing portal and can log in to the new one
                    //          2. "Portal update" email is disabled and will have to be sent manually (only if the setting is false)
                    // 2. Client's Removed from Portal: Client removed from current Portal B, Portal B => None
                    //      Impact: 
                    //          1. Users will be logged out immediately from the existing portal and can log in to the new one
                    //          2. "Portal access removed" email is disabled and will have to be sent manually (only if the setting is false)
                    // 3. Client Added to portal: Client(No existing portal) Added to this current Portal B, None => Portal B
                    //      Impact: "Portal update" email is disabled and will have to be sent manually (only if the setting is false)
                    
                    const isPortalChanged = (
                        PortalSettings.currentPortalInfo && 
                        portalClient.portal &&
                        +portalClient.portal.id !== +PortalSettings.currentPortalInfo.id
                    );
                    const isClientMappedToCurrentPortal = portalClient.originalState === PortalSettings.STATES[0];
                    const isClientRemovedFromPortal = isClientMappedToCurrentPortal && portalClient.state === PortalSettings.STATES[2];
                    const isClientAddedToPortal = !isPortalChanged && !isClientMappedToCurrentPortal && portalClient.state === PortalSettings.STATES[1];
                    
                    if(
                        !isPortalChanged && 
                        !isClientRemovedFromPortal && 
                        !isClientAddedToPortal
                    ) {
                        portalClient.hasImpact = false;
                        return;
                    }
                    
                    portalClient.hasImpact = true;
                    portalClient.newPortalInfo = !isClientRemovedFromPortal ? PortalSettings.getNewPortalInfo() : null;
                    
                    // Admin may lost access to portal, if msp client portal is changed scenarios
                    // New/Edit Portal (Portal B)
                    //      Portal A : Client A(MSP Client), Client B
                    //      Portal B : Add Client A(MSP Client) as a additional client, in this case the admin might lose access
                    //                  if he is looged in portal A and make changes to Portal B
                    const loggedInPortalClients = (PortalSettings.loggedInPortal && PortalSettings.loggedInPortal.clients) || [];
                    const loggedInPortalHasMSPClient = loggedInPortalClients.find(client => +client.id === +PortalSettings.mspClientId);
                    // Check if email setting is disabled for portal removed or update actions
                    // if it is disabled, inform the users with a help text
                    const emailDisabled = PortalSettings.getEmailSettingDisabledStatus(
                        portalClient, 
                        isClientRemovedFromPortal, 
                        (isClientAddedToPortal || isPortalChanged)
                    );
                    if (isPortalChanged || isClientRemovedFromPortal) {
                        if(loggedInPortalHasMSPClient && +portalClient.id === +PortalSettings.mspClientId) {
                            impactMessages.push(I18n.t('js_translations.portal_settings.admin_portal_remove_impact_message'));
                        }
                        impactMessages.push(
                            isClientRemovedFromPortal ? 
                                I18n.t('js_translations.portal_settings.users_removed_from_portal_no_portal_impact_message') : 
                                I18n.t('js_translations.portal_settings.users_removed_from_portal_impact_message'));
                        
                        if (emailDisabled) {
                            impactMessages.push(isClientRemovedFromPortal ? 
                                I18n.t('js_translations.portal_settings.portal_removed_email_disabled_impact_message') :
                                I18n.t('js_translations.portal_settings.portal_update_email_disabled_impact_message')
                            );
                        }
                    }
                    if (isClientAddedToPortal && emailDisabled) {
                        impactMessages.push(I18n.t('js_translations.portal_settings.portal_update_email_disabled_impact_message'));
                    }
                    portalClient.impactMessages = impactMessages;
                })
            }
        },
        getNewPortalInfo: function() {
            const portalTitle = jQuery('input[name="product[portal_attributes][name]"]').val();
            if(PortalSettings.currentPortalInfo && PortalSettings.currentPortalInfo.id) {
                PortalSettings.currentPortalInfo.name = portalTitle;
                return PortalSettings.currentPortalInfo;
            }
            
            return {
                name: portalTitle
            }
        },
        getEmailSettingDisabledStatus: function(client, portalRemoved, portalUpdated) {
            const emailSettings = client.email_settings || {};
            const portalRemovedSettingDisabled = (portalRemoved && !(emailSettings.agent_access_removed && emailSettings.contact_access_removed));
            const portalUpdateSettingDisabled = (portalUpdated && !(emailSettings.agent_access_changed && emailSettings.contact_access_changed));
            return portalUpdateSettingDisabled || portalRemovedSettingDisabled;
        },
        hasClientImpacts: function() {
            if(!PortalSettings || !PortalSettings.portalClientsMap) {
                return false;
            }
            return (PortalSettings.portalClientsMap.filter(function(client) {
                return client.hasImpact
            }) || []).length > 0
        }
    };
}());
