var DesignerFontsRouter = function(){
    page('*', validateFontRoutes);
    page('/support/announcements/:announcementId', blockRoute);
    page('/support/tickets/:ticketId', blockRoute);
    page('/support/employee_onboarding', blockRoute);
    page('/support/employee_onboarding/:onboardingId', blockRoute);
    page('/support/changes/:changeId', blockRoute);
    page('/google/login', blockRoute);
    page('/support/agent_portal/view', blockRoute);
    Router();
}

function validateFontRoutes(ctx, next){
    if(!ctx.pathname.startsWith('/support')) return false;
    next();
}

function blockRoute(){
    return false;
}