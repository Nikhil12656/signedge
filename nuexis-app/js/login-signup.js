import { supabase } from './supabase-client.js';

const authForm = document.getElementById('auth-form');

authForm.addEventListener('submit', async (event) => {
    event.preventDefault();

    const email = document.getElementById('email').value;
    const password = document.getElementById('password').value;

    // First, try to sign in
    let { data: loginData, error: loginError } = await supabase.auth.signInWithPassword({
        email,
        password,
    });

    if (loginError) {
        // If login fails, it might be because the user doesn't exist.
        // Let's try to sign them up instead.
        if (loginError.message.includes('Invalid login credentials')) {
            console.log('User not found, attempting to sign up...');
            let { data: signUpData, error: signUpError } = await supabase.auth.signUp({
                email,
                password,
            });

            if (signUpError) {
                alert(`Error signing up: ${signUpError.message}`);
            } else {
                alert('Sign up successful! Please check your email to confirm your account.');
                // You might want to redirect or update the UI here
            }
        } else {
            alert(`Error logging in: ${loginError.message}`);
        }
    } else if (loginData.user) {
        // If login is successful, redirect to the dashboard
        window.location.href = 'dashboard.html';
    }
});

// Redirect if user is already logged in
supabase.auth.getUser().then(({ data: { user } }) => {
    if (user) {
        window.location.href = 'dashboard.html';
    }
});