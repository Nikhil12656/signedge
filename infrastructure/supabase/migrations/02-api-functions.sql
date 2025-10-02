-- ----------------------------
--  API Function for Device Pairing
-- ----------------------------
create or replace function public.pair_device(p_pairing_code text)
returns json as $$
declare
  v_device record;
begin
  -- Find the device by its pairing code but only if it's currently 'unpaired'.
  -- This prevents re-pairing an already active device.
  update public.devices
  set status = 'online', -- Mark as online immediately
      last_seen = timezone('utc'::text, now())
  where pairing_code = p_pairing_code and status = 'unpaired'
  returning id, organization_id into v_device;

  if v_device is null then
    -- This can happen if the code is wrong or the device is already paired.
    raise exception 'Invalid or already used pairing code';
  end if;

  -- Return the essential IDs to the player. The player should store its deviceId securely.
  return json_build_object(
    'deviceId', v_device.id,
    'organizationId', v_device.organization_id
  );

end;
$$ language plpgsql security definer;


-- ----------------------------
--  API Function for Fetching Content Manifest
-- ----------------------------
create or replace function public.get_device_manifest(p_device_id uuid)
returns json as $$
declare
  v_device record;
  v_schedule record;
  v_playlist_items json;
  v_manifest json;
begin
  -- 1. Find the device and update its heartbeat timestamp.
  update public.devices
  set last_seen = timezone('utc'::text, now()),
      status = 'online'
  where id = p_device_id
  returning * into v_device;

  -- If device ID is invalid, return an empty object.
  if v_device is null then
    return '{}'::json;
  end if;

  -- 2. Find the current active schedule for this device.
  -- It must be within the start and end time.
  select * into v_schedule
  from public.schedules
  where device_id = v_device.id
    and start_time <= timezone('utc'::text, now())
    and end_time >= timezone('utc'::text, now())
  order by created_at desc -- Get the most recently created schedule if multiple overlap
  limit 1;

  -- If no active schedule, return a manifest with an empty playlist.
  if v_schedule is null then
    return json_build_object(
      'deviceId', v_device.id,
      'version', extract(epoch from now()),
      'playlists', '[]'::json
    );
  end if;

  -- 3. Fetch all items for the scheduled playlist and generate signed URLs for the assets.
  select json_agg(
    json_build_object(
      'type', a.type,
      -- Create a signed URL for the asset that expires in 1 hour (3600 seconds).
      -- This ensures secure, time-limited access to the media.
      'url', storage.create_signed_url('assets', a.storage_path, 3600),
      'duration', pi.duration_seconds,
      'assetId', a.id
    )
  ) into v_playlist_items
  from public.playlist_items pi
  join public.assets a on pi.asset_id = a.id
  where pi.playlist_id = v_schedule.playlist_id
  order by pi.sort_order;

  -- 4. Construct the final manifest JSON object.
  v_manifest := json_build_object(
    'deviceId', v_device.id,
    'version', extract(epoch from v_schedule.updated_at), -- Use schedule's last update time as a version number.
    'playlists', json_build_array(
      json_build_object(
        'id', v_schedule.playlist_id,
        'items', coalesce(v_playlist_items, '[]'::json),
        'schedule', json_build_object(
          'start', v_schedule.start_time,
          'end', v_schedule.end_time
        )
      )
    ),
    'overrides', '[]'::json -- Placeholder for the future emergency override feature.
  );

  return v_manifest;
end;
$$ language plpgsql security definer;


-- ----------------------------
--  Grant Permissions
-- ----------------------------
-- The 'anon' role is used by unauthenticated requests from the players.
-- This is secure because the functions are specific and require a hard-to-guess UUID.
grant execute on function public.pair_device(text) to anon;
grant execute on function public.get_device_manifest(uuid) to anon;