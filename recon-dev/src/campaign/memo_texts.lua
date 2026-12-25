--@export (none)
-- ---- texts (the flash game's style; several of each) -----------------------
M.TEXT = {}
M.TEXT.firstPatrol = [[Commander, the pilot knows where to put you down. Getting your boys home is up to you. Press R to open the radio and call for support or extraction.

Search bodies, scout the map and spot enemy troops to earn Intel. Spend it in the Intel menu. The more you keep on hand, the better we can brief you on enemy strength and conditions before your next patrol.

Each successful mission earns Merit. At year's end, your Merit is your percentage chance of another tour. With 60 Merit, your odds are 60%.

Complete the mission and its bonus objective to draw a Kill Card for extra benefits or new equipment. As you rise in rank, you'll also unlock more gear and radio support.]]

M.TEXT.welcome = {
  "Welcome to Vietnam. We have assigned a small recon team to your command and a few weapons have been added to your armory. More soldiers, weapons and missions will be made available as you rank up. One word of advice: watch your Merit. The Task Force keeps a record on every commander in country, and only the ones with a clean record get assigned another tour and get to keep their men. Take the time to familiarize yourself with your office, then start planning Ops. The war won't win itself.",
  "Commander, welcome in country. Your team is small and your armory is light, but both will grow as you earn your rank. Better weapons and bigger missions go to the officers who prove themselves. Keep in mind that your Merit follows you everywhere. When your tour is up, the Task Force decides who stays on and who keeps his team based on it. Get settled in and get to work.",
  "Welcome to the 75th, Commander. A handful of Rangers and a few rifles is what we could spare for now; more men, weapons and missions will come your way as you climb the ranks. Do yourself a favor and keep your Merit up. Commanders with a poor record don't get a second tour, and their men get split up across the Task Force. Your office is ready. Start planning Ops.",
}
-- post-mission, merit gain
M.TEXT.bonus = {
  "I was just backbriefed on the details of your latest sortie. I'm impressed by the actions of your Rangers. They did everything that was asked of them and then some. Bravo Zulu, Commander. I'll be sure to put in a good word for you.",
  "Word of your last patrol made it to this morning's brief. Objective met and the extra mile on top of it. That is exactly the kind of work this Task Force needs. Your name was mentioned in very favorable terms.",
  "Outstanding work on your last mission. Clean, professional and above the standard. I have forwarded a letter of appreciation to the Task Force Commander.",
}
M.TEXT.kills = {
  "I was looking at the kill board in the Ops Room this morning and was shocked by the number of enemy your team bagged on its last sortie (%d). Rangers lead the way!!",
  "Good job on the body count. I've gone over the reports of your last mission and your numbers check out: %d enemy KIA. If you want the job done, just give it to the Rangers.",
  "The S2 shop is still counting the enemy dead from your last patrol. %d confirmed. That is a serious dent in Charlie's numbers in that sector. Keep it up.",
}
M.TEXT.recon = {
  "We wanted to let you know that the map data from your Rangers' detailed reporting is impressive (%d%% of the AO). Knowing the ground that well will make upcoming operations a lot easier. Great work.",
  "The map shop has been working overtime on your team's route reports. Trails, streams, clearings, all of it (%d%% of the AO). That kind of ground truth saves lives. Well done.",
  "Your last patrol report has been passed around the planning cell as an example of what a recon report should look like. %d%% of the AO mapped. The area is a lot less of a mystery thanks to your men.",
}
-- post-mission, merit loss
M.TEXT.failure = {
  "We received word of your team's failure at this morning's brief. I personally recommend that you figure out a way to ensure this does not happen again. Unfortunately, I have no option but to inform the Task Force Commander of your shortcomings.",
  "Your last mission was a failure, plain and simple. Lives and resources were put on the line with nothing to show for it. This will be going in your file.",
  "I have read the after action report of your last patrol. The objective was not met. I expect better from a Ranger commander and so does the Task Force Commander, who has been informed.",
}
M.TEXT.casualties = {
  "Most of today's command briefing was about the number of casualties your chalk has taken (%d). I would like to believe it was bad luck, but your reports suggest it has more to do with your command style. The Task Force Commander will be briefed.",
  "%d of your men did not come back from your last patrol. Every commander loses men in this war, but the way you lost yours raises questions about your judgement. This will be noted.",
  "I had to sign %d letters to families back home this morning because of your last patrol. I am not interested in excuses. I am interested in you bringing your men back. Consider this a formal warning.",
}
M.TEXT.support = {
  "As you may already know, resources are limited in this country. I recognize your men work in small teams with limited firepower, but that does not justify the amount of support they used on the last patrol (%d fire missions). I will be sure to point out your overuse to the Task Force Commander.",
  "The Air Force is asking questions about your team. %d support missions for a single recon patrol is not what we call staying quiet. Spectre is not a taxi service. This is going up the chain.",
  "I have the Air Liaison Officer on my back about the number of fire missions your team called in last time (%d). Recon teams are supposed to see without being seen. You will hear about this from higher.",
}
-- morale memos: what happened, then what complying / ignoring means.
-- who = 'squad' or 'soldier' (%s: the soldier's name)
M.MORALE = {
  { who = 'squad', text = "I will be straight to the point. Your troops have the most eccentric haircuts in the entire Task Force. This is the Army, not a rock and roll band.",
    comply = "Tell the Sergeant Major the men will have fresh buzz cuts by tomorrow.",
    ignore = "There's a war going on and grooming standards should be the least of their concerns." },
  { who = 'squad', text = "I understand that your troops spend a lot of time in the field and can drift from Army grooming standards, but this is getting out of hand. I have seen more creative beards and mustaches in your unit than in all my studies of the Napoleonic Wars. Your men will be clean shaven from now on.",
    comply = "The razors come out tonight. Clean shaven, every one of them.",
    ignore = "A beard keeps the mosquitoes off. Let them be." },
  { who = 'squad', text = "It has been brought to my attention that your team is faking contacts on patrol to justify an early extraction. These are serious allegations. I strongly advise you to address the issue with your team and reinforce the core values of the Army Rangers.",
    comply = "Line the men up and give them a dressing-down. Nobody wins, but it gets the naysayers off your back.",
    ignore = "It's a false statement from someone jealous of the freedom of action your unit enjoys." },
  { who = 'squad', text = "It has come to our attention that soldiers are sneaking off base after curfew to mingle with the local population. It goes without saying that if any of your Rangers are involved in this, it will be enough to shut your chalk down on the spot. Consider yourself warned.",
    comply = "Bed checks every night and the curfew enforced to the minute.",
    ignore = "Your men work hard. What they do on their own time is their business." },
  { who = 'squad', text = "It has been reported that your unit is running an unauthorized bar tent. Let me remind you of the camp drinking policy: all personnel, your very special Rangers included, drink at the main mess tent and nowhere else. Correct the situation.",
    comply = "Tear the tent down and send the beer back to the main mess.",
    ignore = "The Rangers' tent stays. It's the only place your men can unwind." },
  { who = 'squad', text = "Rumor has it that some of your men stray outside their mission parameters just to stand on the Ho Chi Minh Trail. Let me be clear: this initiation ritual puts lives and resources at risk for no reason. Put a stop to it immediately.",
    comply = "The tradition ends today. Anyone caught near the trail off mission gets charged.",
    ignore = "It's a Ranger tradition. Your men know the risks." },
  { who = 'squad', text = "I have had complaints from the support troops that your men test fire their weapons early in the morning before their missions. This is neither safe nor necessary. Tell your men to stop waking up the hard-working support troops.",
    comply = "No more test firing in camp. Weapons get checked at the range or not at all.",
    ignore = "A weapon that hasn't been test fired is a weapon you can't trust. They keep doing it." },
  { who = 'squad', text = "Your men have been reported to be keeping a wild animal inside their barracks. Besides the obvious risk of disease, it is against policy to keep a private zoo. Get rid of it.",
    comply = "The monkey goes back to the jungle. Orders are orders.",
    ignore = "That monkey is the team mascot and nobody is touching him." },
  { who = 'squad', text = "It appears your men celebrated a little too hard last night. According to the duty report, drunk troops from your barracks fired a para flare around midnight and lit up the whole camp for every VC gunner in the province. If we take rockets this week, it is on you. Fix your discipline issues.",
    comply = "Confined to barracks and no alcohol for the week.",
    ignore = "They just came back from a rough patrol. Let it slide this once." },
  { who = 'squad', text = "Today your men chewed out a supply clerk who was only following the previous CO's instructions. The policy stands: NCOs get one soda and two beers a day, officers four of each. Please educate your men on the rank structure.",
    comply = "Have the men apologize to the supply clerk and stick to the ration.",
    ignore = "Two beers a day after what your men go through is a joke. You back them up." },
  { who = 'soldier', text = "It has come to our attention that %s was being extremely disrespectful to an officer earlier today at the helipad. I strongly recommend that you get a grip on your men's behavior before we move forward with formal charges of insubordination.",
    comply = "Dress him down in front of the officer and put him on extra duty.",
    ignore = "Knowing your man, the officer probably had it coming." },
  { who = 'soldier', text = "The MPs escorted one of your men to the Duty Officer this morning. According to the report, %s started a fight while drinking at the mess. I suggest you start showing some leadership and deal with this.",
    comply = "Extra duties and no pass for him until further notice.",
    ignore = "Rangers fight. Better at the mess than in the field." },
  { who = 'soldier', text = "The MPs report that they found %s passed out in the ditch behind the shacks this morning, drunk out of his skull and lying in his own vomit. I expected better from your unit. Control your men.",
    comply = "Have him clean the latrines for the week and sober up.",
    ignore = "Everyone needs to let off steam once in a while." },
  { who = 'soldier', text = "Sir, %s was brought back this morning from one of the less reputable establishments in the local village. He showed no intention of sobering up or returning to duty. This conduct is unacceptable and will not go unpunished. I'll leave the matter to you.",
    comply = "He's confined to camp and loses his next R&R.",
    ignore = "He came back, didn't he? Nothing to see here." },
  { who = 'soldier', text = "This memo is to report an incident at the range today. %s had a negligent discharge while clearing his weapon. He was clearly fatigued and unfocused. I suggest you deal with this before someone gets killed.",
    comply = "Formal reprimand and remedial weapon handling drills.",
    ignore = "The man is exhausted, not careless. You'll handle it your own way." },
  { who = 'soldier', text = "We found a service weapon at the helipad today. We ran the serial and it belongs to %s. Incidents like this make you and the Rangers look very bad. When we returned it, your Ranger looked like he hadn't slept in a month.",
    comply = "Charge him for the lost weapon. He'll remember it next time.",
    ignore = "Thank the MPs for finding it and leave the man alone." },
}
-- sent away: other assignments, leave, training (skill)
M.AWAY = {
  { kind = 'duty', text = "The supply depot needs help from every section for a base-wide inventory. %s has been attached to us for a week. No one is too special for supply work.",
    back = "%s is back from the supply depot. The inventory is done and we thank you for the loan." },
  { kind = 'duty', text = "The Saigon post office needs extra hands to get through the monthly mail backlog. %s has been tasked to help them for the next week.",
    back = "%s is back from the post office in Saigon. The mail should flow again." },
  { kind = 'duty', text = "The rainy season has hit the nearby villages hard and many homes were damaged. We are running a program to help the locals rebuild. %s will be under our command for a week, clearing debris.",
    back = "%s is back from the village relief program. The locals were grateful." },
  { kind = 'duty', text = "The Recondo School is short on instructors for its next serial. %s has been picked to help teach it for a week. We know it costs your team a man, but those students are the next generation of recon men.",
    back = "%s is back from instructing at the Recondo School. The students learned a thing or two." },
  { kind = 'leave', text = "This is to inform you that %s is going on R&R in a local village for a week. Hopefully this will give him the rest he needs to carry on with operations.",
    back = "This is to inform you that %s is back from his R&R in a local village. Hopefully he is rested enough to carry on with operations." },
  { kind = 'leave', text = "%s has been granted a week of R&R in Saigon. Effective immediately.",
    back = "This is to inform you that %s is back from his R&R in Saigon. He had better start acting like he has his act together." },
  { kind = 'leave', text = "%s is flying back stateside for a week on compassionate leave. A family matter. The Red Cross will bring him back to you.",
    back = "This is to inform you that %s is back from stateside. Let's make sure this man puts his remaining time in theater to good use, shall we?" },
  { kind = 'train', skill = 'Combat', text = "A last-minute spot opened on next week's combat training course at Khe Sanh. %s has been loaded on it.",
    back = "Sir, %s represented your company with honor and passed the combat training course. It is always a pleasure to deal with professional soldiers such as your Rangers." },
  { kind = 'train', skill = 'Medic', text = "To improve our survivability, the Task Force Commander requested spots on the upcoming combat medical course in Saigon. %s will be attending.",
    back = "This memo is to inform you that %s has completed the combat medical course. I must say we were impressed by the medical knowledge he had already acquired during his Ranger training." },
  { kind = 'train', skill = 'Demo', text = "The in-theater Combat Engineer Course starts its demolition phase next week. The school's CO granted us a spot, and %s is the man going.",
    back = "%s has passed the demolition course. May the training serve your team well and help keep them alive." },
  { kind = 'train', skill = 'Spot', text = "Marine Recon and the LRRPs are running an exchange program. %s has been selected for a week of training in advanced scouting techniques. Lucky guy!",
    back = "Not bad for an Army guy. %s has passed the scouting phase of the Marine Recon course. Looking forward to collaborating with your company again in the future. Semper Fi." },
  { kind = 'train', skill = 'Stealth', text = "The in-theater sniper course is starting its infiltration phase. We have secured a spot for one of your Rangers, and %s has been nominated.",
    back = "%s has passed the infiltration phase of the sniper course. We are satisfied with your Ranger's abilities and hope his new skill set makes him a force multiplier." },
  { kind = 'train', skill = 'Comms', text = "The Forward Air Control course is running at Bien Hoa Air Base. A spot came up for one of your men, and %s is on it. A great opportunity to sharpen his radio procedure and his control of air assets.",
    back = "%s has passed the Forward Air Control course and can now direct air strikes and artillery over the radio. Good luck." },
  { kind = 'train', skill = 'Viet', text = "Looks like the weirdos from Psy Ops are running a familiarization course in Nha Trang. %s has been sent to attend.",
    back = "This is to inform you that %s has met the standard on his Psy Ops training and will hopefully be an asset in dealing with the local population. Good job." },
}

