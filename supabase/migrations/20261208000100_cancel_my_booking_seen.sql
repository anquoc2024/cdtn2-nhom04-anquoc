-- BUG-05 (TC-M16): khách tự hủy lịch thì không gắn nhãn "Mới cập nhật" (FR23).
-- Nhãn chỉ dành cho thay đổi do tiệm thực hiện; lịch khách vừa tự hủy được đánh dấu là đã xem.
create or replace function public.cancel_my_booking(p_booking_id bigint, p_reason text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare b public.bookings;
begin
  if auth.uid() is null then raise exception 'NOT_AUTHENTICATED'; end if;
  if char_length(btrim(coalesce(p_reason, ''))) = 0 then raise exception 'REASON_REQUIRED'; end if;
  select * into b from public.bookings where id = p_booking_id and user_id = auth.uid() for update;
  if b.id is null then raise exception 'NOT_FOUND'; end if;
  if b.status not in ('pending', 'confirmed') or b.start_at - now() < interval '2 hours' then
    raise exception 'CANNOT_CANCEL';
  end if;
  update public.bookings set status = 'cancelled', reason = left(btrim(p_reason), 300),
                             user_seen_at = now()                     -- FR23: khách tự hủy, không cần báo lại
   where id = b.id returning * into b;
  return private.booking_json(b);
end $$;
