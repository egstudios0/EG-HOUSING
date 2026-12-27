-- The real estate job: grades, what each grade may do and what an agent earns.
return {
    -- ===== Job =====
    -- The job is added to the framework when the script starts. Give it with /setjob id realestate 0-2
    job = {
        name = 'realestate',
        label = '@job.label',
        grades = {
            [0] = { name = '@job.trainee', payment = 50 },              -- shows homes, sells and rents them
            [1] = { name = '@job.agent', payment = 75 },                -- also builds new homes as drafts
            [2] = { name = '@job.senior', payment = 100, isboss = true }, -- also publishes, edits and deletes
        },
    },
    grade = { sell = 0, build = 1, publish = 2 },
    commission = 0.06,          -- the agent's part of a sale, paid by the seller. Never paid for a home the agent buys
}
