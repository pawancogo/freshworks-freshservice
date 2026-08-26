export default function accountModeRoutes(server) {
    server.get('/itil/account_settings/mode_switch_details', () => ({
        valid: true,
        portals_to_review: [],
        solution_categories_to_review: []
    }));
    server.post('/itil/account_settings/disable_msp_plugin', () => new Response(204, {}, {}));
    server.post('/itil/account_settings/enable_msp_plugin', () => new Response(204, {}, {}));
}
