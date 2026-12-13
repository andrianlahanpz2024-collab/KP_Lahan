-- Політики доступу Supabase Storage (Storage Policies) для навчального проєкту Bike Diary
-- Призначено для публічного bucket `images` (завдання 8b: дозволено завантаження без Supabase-автентифікації,
-- оскільки авторизація користувачів реалізована через Firebase Authentication).

-- 1. Створення публічного bucket `images` (якщо ще не створений через UI)
insert into storage.buckets (id, name, public)
values ('images', 'images', true)
on conflict (id) do nothing;

-- 2. Дозвіл на перегляд файлів для всіх користувачів (SELECT)
create policy "Public read access for images"
on storage.objects for select
to public
using (bucket_id = 'images');

-- 3. Дозвіл на завантаження файлів у вкладені директорії users/... (INSERT)
create policy "Allow educational upload to images bucket"
on storage.objects for insert
to public
with check (
  bucket_id = 'images'
  and name like 'users/%'
);

-- 4. Дозвіл на оновлення файлів у директоріях users/... (UPDATE)
create policy "Allow educational update in images bucket"
on storage.objects for update
to public
using (bucket_id = 'images' and name like 'users/%');

-- 5. Дозвіл на видалення файлів у директоріях users/... (DELETE)
create policy "Allow educational delete in images bucket"
on storage.objects for delete
to public
using (bucket_id = 'images' and name like 'users/%');
