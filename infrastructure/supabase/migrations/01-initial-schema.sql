-- ----------------------------
--  Enable necessary extensions
-- ----------------------------
create extension if not exists "uuid-ossp";

-- ----------------------------
--  Create custom types
-- ----------------------------
create type public.app_role as enum ('admin', 'manager', 'content');
create type public.asset_type as enum ('image', 'video', 'html', 'pdf', 'font');
create type public.device_status as enum ('online', 'offline', 'unpaired');

-- ----------------------------
--  Create organizations table
-- ----------------------------
create table public.organizations (
    id uuid default uuid_generate_v4() not null primary key,
    name text not null,
    created_at timestamp with time zone default timezone('utc'::text, now()) not null,
    updated_at timestamp with time zone default timezone('utc'::text, now()) not null
);
comment on table public.organizations is 'Holds all organizations, acting as tenants.';

-- ----------------------------
--  Create profiles table for users
-- ----------------------------
create table public.profiles (
    id uuid not null primary key references auth.users(id) on delete cascade,
    organization_id uuid not null references public.organizations(id) on delete cascade,
    full_name text,
    role app_role not null default 'content',
    created_at timestamp with time zone default timezone('utc'::text, now()) not null,
    updated_at timestamp with time zone default timezone('utc'::text, now()) not null,
    unique(id, organization_id)
);
comment on table public.profiles is 'Holds user profile information and their role within an organization.';

-- ----------------------------
--  Function to create a new organization and an admin user for it
-- ----------------------------
create function public.create_new_organization(org_name text, user_id uuid, user_full_name text)
returns uuid as $$
declare
  org_id uuid;
begin
  -- Create the organization
  insert into public.organizations (name) values (org_name) returning id into org_id;

  -- Create the user profile and assign them as admin
  insert into public.profiles (id, organization_id, full_name, role)
  values (user_id, org_id, user_full_name, 'admin');

  return org_id;
end;
$$ language plpgsql security definer;

-- ----------------------------
--  Create devices table
-- ----------------------------
create table public.devices (
    id uuid default uuid_generate_v4() not null primary key,
    organization_id uuid not null references public.organizations(id) on delete cascade,
    name text not null,
    pairing_code text not null unique,
    status device_status not null default 'unpaired',
    last_seen timestamp with time zone,
    created_at timestamp with time zone default timezone('utc'::text, now()) not null,
    updated_at timestamp with time zone default timezone('utc'::text, now()) not null
);
comment on table public.devices is 'Represents physical playback devices.';
create index on public.devices (organization_id);

-- ----------------------------
--  Create assets table
-- ----------------------------
create table public.assets (
    id uuid default uuid_generate_v4() not null primary key,
    organization_id uuid not null references public.organizations(id) on delete cascade,
    name text not null,
    type asset_type not null,
    storage_path text not null, -- Path in Supabase storage
    created_by uuid not null references public.profiles(id) on delete set null,
    created_at timestamp with time zone default timezone('utc'::text, now()) not null,
    updated_at timestamp with time zone default timezone('utc'::text, now()) not null
);
comment on table public.assets is 'Stores metadata for uploaded media files.';
create index on public.assets (organization_id);

-- ----------------------------
--  Create playlists table
-- ----------------------------
create table public.playlists (
    id uuid default uuid_generate_v4() not null primary key,
    organization_id uuid not null references public.organizations(id) on delete cascade,
    name text not null,
    created_by uuid references public.profiles(id) on delete set null,
    created_at timestamp with time zone default timezone('utc'::text, now()) not null,
    updated_at timestamp with time zone default timezone('utc'::text, now()) not null
);
comment on table public.playlists is 'A collection of assets to be played in sequence.';
create index on public.playlists (organization_id);

-- ----------------------------
--  Create playlist_items join table
-- ----------------------------
create table public.playlist_items (
    id uuid default uuid_generate_v4() not null primary key,
    playlist_id uuid not null references public.playlists(id) on delete cascade,
    asset_id uuid not null references public.assets(id) on delete cascade,
    sort_order integer not null,
    duration_seconds integer not null default 10,
    created_at timestamp with time zone default timezone('utc'::text, now()) not null
);
comment on table public.playlist_items is 'Associates assets with playlists.';
create index on public.playlist_items (playlist_id);
create index on public.playlist_items (asset_id);

-- ----------------------------
--  Create schedules table
-- ----------------------------
create table public.schedules (
    id uuid default uuid_generate_v4() not null primary key,
    organization_id uuid not null references public.organizations(id) on delete cascade,
    playlist_id uuid not null references public.playlists(id) on delete cascade,
    device_id uuid not null references public.devices(id) on delete cascade,
    start_time timestamp with time zone not null,
    end_time timestamp with time zone not null,
    created_by uuid references public.profiles(id) on delete set null,
    created_at timestamp with time zone default timezone('utc'::text, now()) not null,
    unique(device_id, start_time, end_time)
);
comment on table public.schedules is 'Schedules a playlist to a device for a specific time window.';
create index on public.schedules (organization_id);
create index on public.schedules (device_id);


-- ----------------------------
--  ROW LEVEL SECURITY (RLS)
-- ----------------------------

-- Helper function to get the organization ID of the currently authenticated user
create function auth.current_user_org_id()
returns uuid as $$
  select organization_id from public.profiles where id = auth.uid();
$$ language sql stable;

-- Enable RLS on all relevant tables
alter table public.organizations enable row level security;
alter table public.profiles enable row level security;
alter table public.devices enable row level security;
alter table public.assets enable row level security;
alter table public.playlists enable row level security;
alter table public.playlist_items enable row level security;
alter table public.schedules enable row level security;

-- ----------------------------
--  RLS Policies for `organizations`
-- ----------------------------
create policy "Users can see their own organization"
  on public.organizations for select
  using ( id = auth.current_user_org_id() );

-- ----------------------------
--  RLS Policies for `profiles`
-- ----------------------------
create policy "Users can see profiles in their own organization"
  on public.profiles for select
  using ( organization_id = auth.current_user_org_id() );

create policy "Users can update their own profile"
  on public.profiles for update
  using ( id = auth.uid() );

create policy "Admins can manage profiles in their organization"
  on public.profiles for all
  using ( organization_id = auth.current_user_org_id() and (select role from public.profiles where id = auth.uid()) = 'admin' );

-- ----------------------------
--  RLS Policies for `devices`
-- ----------------------------
create policy "Users can manage devices in their own organization"
  on public.devices for all
  using ( organization_id = auth.current_user_org_id() );

-- ----------------------------
--  RLS Policies for `assets`
-- ----------------------------
create policy "Users can manage assets in their own organization"
  on public.assets for all
  using ( organization_id = auth.current_user_org_id() );

-- ----------------------------
--  RLS Policies for `playlists`
-- ----------------------------
create policy "Users can manage playlists in their own organization"
  on public.playlists for all
  using ( organization_id = auth.current_user_org_id() );

-- ----------------------------
--  RLS Policies for `playlist_items`
-- ----------------------------
create policy "Users can manage playlist items in their own organization"
  on public.playlist_items for all
  using ( playlist_id in (select id from public.playlists where organization_id = auth.current_user_org_id()) );

-- ----------------------------
--  RLS Policies for `schedules`
-- ----------------------------
create policy "Users can manage schedules in their own organization"
  on public.schedules for all
  using ( organization_id = auth.current_user_org_id() );

-- ----------------------------
--  Setup Storage Bucket
-- ----------------------------
insert into storage.buckets (id, name, public)
values ('assets', 'assets', false)
on conflict (id) do nothing;

-- ----------------------------
-- RLS Policies for Storage
-- ----------------------------
create policy "Users can upload assets in their organization"
  on storage.objects for insert with check (
    bucket_id = 'assets' and
    (storage.foldername(name))[1] = (auth.current_user_org_id())::text
  );

create policy "Users can view assets in their own organization"
  on storage.objects for select using (
    bucket_id = 'assets' and
    (storage.foldername(name))[1] = (auth.current_user_org_id())::text
  );

create policy "Users can delete assets in their own organization"
  on storage.objects for delete using (
    bucket_id = 'assets' and
    (storage.foldername(name))[1] = (auth.current_user_org_id())::text
  );

-- ----------------------------
--  Seed Data (Optional, for demonstration)
-- ----------------------------
-- This section can be commented out or modified for production.
-- It requires a user to exist first. You would typically create a user,
-- then call create_new_organization(org_name, user_id, user_full_name)
-- to seed the first organization and admin.
-- Example of how to do it in SQL after a user signs up:
-- SELECT create_new_organization('Default Corp', 'user-uuid-from-auth.users', 'Admin User');