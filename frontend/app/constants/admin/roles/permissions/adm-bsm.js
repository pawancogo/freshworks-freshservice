const ADM_BSM = {
    id: "adm_bsm",
    info_banner: true,
    children: [{
        dom_type: "check_box",
        id: "view_adm_bsm_ag",
        class: "nested",
        children: [{
            dom_type: "check_box",
            id: "create_adm_bsm_ag",
            class: "manage"
        },
        {
            dom_type: "check_box",
            id: "edit_adm_bsm_ag",
            class: "manage"
        },
        {
            dom_type: 'check_box',
            id: 'delete_adm_bsm_ag',
            class: "manage"
        }
        ]
    },
    {
        dom_type: "check_box",
        id: "view_adm_bsm_bs",
        class: "nested",
        children: [{
            dom_type: "check_box",
            id: "create_adm_bsm_bs",
            class: "manage"
        },
        {
            dom_type: "check_box",
            id: "edit_adm_bsm_bs",
            class: "manage"
        },
        {
            dom_type: 'check_box',
            id: 'delete_adm_bsm_bs',
            class: "manage"
        }
        ]
    }
    ],
    conditionalPermissions: () => {
    }
};

export {
    ADM_BSM
}
