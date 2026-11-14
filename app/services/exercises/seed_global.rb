module Exercises
  # Idempotent seed of the global catalogue. English names live here; Polish ones in i18n under exercises.names.<slug>.
  class SeedGlobal
    DATA = [
      %w[bench_press Bench\ press chest reps Barbell], %w[incline_dumbbell_press Incline\ dumbbell\ press chest reps Dumbbells],
      %w[push_up Push-up chest reps], %w[chest_fly Chest\ fly chest reps Dumbbells], %w[dips Dips chest reps],
      %w[pull_up Pull-up back reps], %w[barbell_row Barbell\ row back reps Barbell], %w[lat_pulldown Lat\ pulldown back reps Cable],
      %w[seated_cable_row Seated\ cable\ row back reps Cable], %w[deadlift Deadlift back reps Barbell],
      %w[squat Squat legs reps Barbell], %w[leg_press Leg\ press legs reps Machine], %w[lunge Lunge legs reps Dumbbells],
      %w[romanian_deadlift Romanian\ deadlift legs reps Barbell], %w[leg_curl Leg\ curl legs reps Machine],
      %w[leg_extension Leg\ extension legs reps Machine], %w[calf_raise Calf\ raise legs reps], %w[hip_thrust Hip\ thrust legs reps Barbell],
      %w[overhead_press Overhead\ press shoulders reps Barbell], %w[lateral_raise Lateral\ raise shoulders reps Dumbbells],
      %w[face_pull Face\ pull shoulders reps Cable], %w[rear_delt_fly Rear\ delt\ fly shoulders reps Dumbbells],
      %w[biceps_curl Biceps\ curl arms reps Dumbbells], %w[hammer_curl Hammer\ curl arms reps Dumbbells],
      %w[triceps_pushdown Triceps\ pushdown arms reps Cable], %w[skull_crusher Skull\ crusher arms reps Barbell],
      %w[plank Plank core time], %w[side_plank Side\ plank core time], %w[crunch Crunch core reps],
      %w[hanging_leg_raise Hanging\ leg\ raise core reps], %w[russian_twist Russian\ twist core reps], %w[ab_wheel Ab\ wheel core reps],
      %w[running Running cardio distance], %w[walking Walking cardio distance], %w[stationary_bike Stationary\ bike cardio time Bike],
      %w[rowing_machine Rowing\ machine cardio time Machine], %w[jump_rope Jump\ rope cardio time],
      %w[burpee Burpee full_body reps], %w[kettlebell_swing Kettlebell\ swing full_body reps Kettlebell],
      %w[farmers_walk Farmer's\ walk full_body distance Dumbbells]
    ].map { |slug, name, group, kind, equipment| { slug:, name:, muscle_group: group, kind:, equipment: } }.freeze

    def self.call = new.call

    def call
      DATA.each do |row|
        exercise = Exercise.global.find_or_initialize_by(slug: row[:slug])
        exercise.update!(row.except(:slug))
      end
      DATA.size
    end
  end
end
