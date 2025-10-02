# Panasonic SignEdge - Digital Signage Platform

Panasonic SignEdge is a modern, scalable, and production-ready digital signage platform. It provides a complete end-to-end solution, including a web-based Content Management System (CMS), a high-reliability playback client, and a robust backend powered by Supabase.

![Architecture Diagram](docs/architecture.svg)

## Features (Current Implementation)

*   **Multi-Tenant Architecture**: Organizations are fully isolated.
*   **User Management**: Role-based access control (Admin, Manager, Content Creator).
*   **Device Management**: Add and view devices, with unique pairing codes for secure enrollment.
*   **Supabase Backend**: Leverages PostgreSQL, Auth, and Storage for a secure and scalable foundation.
*   **Web-based CMS**: A Next.js, TypeScript, and Tailwind CSS application for managing the platform.
*   **Electron Player Client**: A cross-platform player built with Electron and React.

## Monorepo Structure

The project is organized as a monorepo with the following structure:

-   `/frontend`: The Next.js web application for the CMS.
-   `/player`: The Electron application for the playback client.
-   `/infrastructure`: Contains all the infrastructure-as-code, including the local Docker Compose setup and Supabase database migrations.
-   `/docs`: Project documentation, including the architecture diagram.

---

## Local Development Setup

### Prerequisites

*   [Docker](https://www.docker.com/get-started) and Docker Compose
*   [Node.js](https://nodejs.org/) (v18 or later)
*   [npm](https://www.npmjs.com/) (or your preferred package manager)

### 1. Configure Environment Variables

The project uses a `.env` file for configuration. Start by copying the example file:

```bash
cp .env.example .env
```

The default values in `.env.example` are configured to work with the local Docker Compose setup and do not need to be changed for local development.

### 2. Start the Backend Infrastructure

The entire backend (PostgreSQL database, Supabase Studio, API gateway) runs in Docker. This command will start all services and automatically apply the database migrations located in `/infrastructure/supabase/migrations`.

```bash
docker-compose up
```

Once running, you can access the following services:

*   **API Gateway**: `http://localhost:8000`
*   **Supabase Studio (Admin UI)**: `http://localhost:3000`

### 3. Install Frontend Dependencies

Navigate to the frontend directory and install the required packages.

```bash
cd frontend
npm install
```

### 4. Run the Frontend CMS

Start the Next.js development server.

```bash
npm run dev
```

The CMS will be available at **http://localhost:3001**. You can now sign up as a new user. The first user for a new organization is automatically assigned the 'admin' role.

### 5. Install Player Dependencies

In a new terminal, navigate to the player directory and install its dependencies.

```bash
cd player
npm install
```

### 6. Run the Playback Client

Start the Electron application.

```bash
npm start
```

This will launch the player window, which currently shows an "Initializing..." screen. The next steps in development will involve implementing the device pairing flow from this client.

---

## How it Works

1.  **Admin Experience**: An administrator signs up and logs into the CMS. They can add a new device, which generates a unique 6-character pairing code.
2.  **Device Enrollment**: The pairing code is entered into the playback client (or a future version of it). The client calls the `pair_device` API endpoint.
3.  **Content Delivery**: The paired client periodically calls the `get_device_manifest` endpoint. This API returns a JSON object containing a list of playlists and assets to display. Asset URLs are pre-signed and expire after one hour for security.
4.  **Playback**: The client downloads the assets from the signed URLs, caches them locally, and begins playback according to the schedule.