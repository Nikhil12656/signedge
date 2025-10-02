import './index.css';
import * as React from 'react';
import { createRoot } from 'react-dom/client';
import App from './App';

// Get the root element from the HTML
const rootElement = document.getElementById('root');
if (!rootElement) {
  throw new Error("Could not find the root element to mount the app.");
}

// Create a root and render the App component
const root = createRoot(rootElement);
root.render(React.createElement(App));