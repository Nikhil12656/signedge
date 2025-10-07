import { supabase } from './supabase-client.js';

async function checkUserSession() {
    const { data: { user } } = await supabase.auth.getUser();

    if (user) {
        // If user is logged in, redirect to the dashboard
        window.location.href = 'dashboard.html';
    } else {
        // If user is not logged in, redirect to the login page
        window.location.href = 'login-signup.html';
    }
}

// Check the user session when the page loads
document.addEventListener('DOMContentLoaded', () => {
    checkUserSession();
});