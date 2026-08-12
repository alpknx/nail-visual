CREATE INDEX "idx_master_overrides_master_start" ON "master_overrides" USING btree ("master_id","start_datetime_utc");--> statement-breakpoint
CREATE INDEX "idx_master_profiles_location" ON "master_profiles" USING gist ("location");--> statement-breakpoint
CREATE INDEX "idx_post_tags_tag_id" ON "post_tags" USING btree ("tag_id");--> statement-breakpoint
ALTER TABLE "bookings" ADD CONSTRAINT "bookings_client_xor_guest" CHECK (("bookings"."client_id" IS NULL) <> ("bookings"."guest_name" IS NULL));--> statement-breakpoint
ALTER TABLE "reviews" ADD CONSTRAINT "reviews_rating_range" CHECK ("reviews"."rating" BETWEEN 1 AND 5);--> statement-breakpoint
-- Needed so one GIST index can combine an equality column (master_id) with
-- a range-overlap column (the tstzrange built below) in a single exclusion
-- constraint.
CREATE EXTENSION IF NOT EXISTS "btree_gist";--> statement-breakpoint
-- Closes the TOCTOU race in createBooking(): getAvailableSlots() and the
-- INSERT run as separate statements with no transaction/lock between them,
-- so two concurrent requests can both pass the availability check before
-- either commits. This constraint makes the database itself refuse a
-- second overlapping booking for the same master, no matter what the
-- application checked beforehand. '[)' matches the app's own half-open
-- slot math (a 14:00-15:00 booking does not conflict with one starting 15:00).
-- Partial WHERE lets a cancelled booking's time free back up for reuse.
ALTER TABLE "bookings" ADD CONSTRAINT "bookings_no_overlap" EXCLUDE USING gist (
	"master_id" WITH =,
	tstzrange("start_datetime_utc", "end_datetime_utc", '[)') WITH &&
) WHERE (status <> 'cancelled');