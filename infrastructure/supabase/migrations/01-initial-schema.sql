-- ----------------------------
--  Enable necessary extensions
-- ----------------------------
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- ----------------------------
--  Table Schemas
-- ----------------------------

-- Create profiles table (extends auth.users)
CREATE TABLE IF NOT EXISTS public.profiles (
    id UUID REFERENCES auth.users(id) ON DELETE CASCADE PRIMARY KEY,
    email TEXT UNIQUE NOT NULL,
    full_name TEXT,
    avatar_url TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create media_files table first as screens references it
CREATE TABLE IF NOT EXISTS public.media_files (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
    file_name TEXT NOT NULL,
    file_size BIGINT NOT NULL,
    file_type TEXT NOT NULL,
    file_url TEXT NOT NULL,
    thumbnail_url TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create screens table
CREATE TABLE IF NOT EXISTS public.screens (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    name TEXT NOT NULL,
    screen_id_key TEXT UNIQUE NOT NULL,
    status TEXT NOT NULL DEFAULT 'unpaired' CHECK (status IN ('unpaired', 'paired', 'offline')),
    owner_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
    selected_media_id UUID REFERENCES public.media_files(id) ON DELETE SET NULL,
    content_updated_at TIMESTAMP WITH TIME ZONE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create pairing_code table
CREATE TABLE IF NOT EXISTS public.pairing_code (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
    code TEXT UNIQUE NOT NULL,
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create pairing_events table
CREATE TABLE IF NOT EXISTS public.pairing_events (
    id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
    device_id TEXT NOT NULL,
    pairing_code TEXT NOT NULL,
    target_user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
    initiator_user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
    event_type TEXT NOT NULL DEFAULT 'pairing_request' CHECK (event_type IN ('pairing_request', 'pairing_confirmed', 'pairing_rejected')),
    processed BOOLEAN DEFAULT false,
    screen_name TEXT,
    screen_id_key TEXT,
    content_url TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- ----------------------------
--  Indexes for Performance
-- ----------------------------
CREATE INDEX IF NOT EXISTS idx_screens_owner_id ON public.screens(owner_id);
CREATE INDEX IF NOT EXISTS idx_screens_screen_id_key ON public.screens(screen_id_key);
CREATE INDEX IF NOT EXISTS idx_media_files_user_id ON public.media_files(user_id);
CREATE INDEX IF NOT EXISTS idx_pairing_code_user_id ON public.pairing_code(user_id);
CREATE INDEX IF NOT EXISTS idx_pairing_code_code ON public.pairing_code(code);
CREATE INDEX IF NOT EXISTS idx_pairing_events_target_user_id ON public.pairing_events(target_user_id);
CREATE INDEX IF NOT EXISTS idx_pairing_events_device_id ON public.pairing_events(device_id);

-- ----------------------------
--  Functions and Triggers
-- ----------------------------

-- Create updated_at trigger function
CREATE OR REPLACE FUNCTION public.update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ language 'plpgsql';

-- Add updated_at triggers to all tables
CREATE TRIGGER update_profiles_updated_at BEFORE UPDATE ON public.profiles FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();
CREATE TRIGGER update_screens_updated_at BEFORE UPDATE ON public.screens FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();
CREATE TRIGGER update_media_files_updated_at BEFORE UPDATE ON public.media_files FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();
CREATE TRIGGER update_pairing_code_updated_at BEFORE UPDATE ON public.pairing_code FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();
CREATE TRIGGER update_pairing_events_updated_at BEFORE UPDATE ON public.pairing_events FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

-- Create function to handle new user registration
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
    INSERT INTO public.profiles (id, email, full_name, avatar_url)
    VALUES (NEW.id, NEW.email, NEW.raw_user_meta_data->>'full_name', NEW.raw_user_meta_data->>'avatar_url');
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Create trigger for new user registration
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
    AFTER INSERT ON auth.users
    FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- ----------------------------
--  Row Level Security (RLS)
-- ----------------------------

-- Enable RLS on all tables
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.screens ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.media_files ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.pairing_code ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.pairing_events ENABLE ROW LEVEL SECURITY;

-- Profiles Table Policies
CREATE POLICY "Users can view own profile" ON public.profiles FOR SELECT USING (auth.uid() = id);
CREATE POLICY "Users can update own profile" ON public.profiles FOR UPDATE USING (auth.uid() = id);
CREATE POLICY "Users can insert own profile" ON public.profiles FOR INSERT WITH CHECK (auth.uid() = id);

-- Screens Table Policies
CREATE POLICY "Users can manage their own screens" ON public.screens FOR ALL USING (auth.uid() = owner_id);

-- Media Files Table Policies
CREATE POLICY "Users can manage their own media files" ON public.media_files FOR ALL USING (auth.uid() = user_id);

-- Pairing Code Table Policies
CREATE POLICY "Users can manage their own pairing codes" ON public.pairing_code FOR ALL USING (auth.uid() = user_id);
CREATE POLICY "Authenticated users can view active pairing codes" ON public.pairing_code FOR SELECT USING (is_active = true);

-- Pairing Events Table Policies
CREATE POLICY "Users can view events they are involved in" ON public.pairing_events FOR SELECT USING (auth.uid() = target_user_id OR auth.uid() = initiator_user_id);
CREATE POLICY "Users can insert events they initiate" ON public.pairing_events FOR INSERT WITH CHECK (auth.uid() = initiator_user_id);
CREATE POLICY "Users can update events targeting them" ON public.pairing_events FOR UPDATE USING (auth.uid() = target_user_id);

-- ----------------------------
--  Storage
-- ----------------------------

-- Create Storage Bucket
INSERT INTO storage.buckets (id, name, public)
VALUES ('media-files', 'media-files', true)
ON CONFLICT (id) DO NOTHING;

-- Storage RLS Policies
CREATE POLICY "Users can manage their own folder"
  ON storage.objects FOR ALL
  USING (bucket_id = 'media-files' AND auth.uid()::text = (storage.foldername(name))[1])
  WITH CHECK (bucket_id = 'media-files' AND auth.uid()::text = (storage.foldername(name))[1]);

-- ----------------------------
--  Real-time
-- ----------------------------
BEGIN;
  DROP PUBLICATION IF EXISTS supabase_realtime;
  CREATE PUBLICATION supabase_realtime FOR TABLE screens, media_files, pairing_events, pairing_code;
COMMIT;