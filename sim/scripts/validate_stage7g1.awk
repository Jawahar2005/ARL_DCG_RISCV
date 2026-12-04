
NR==FNR {

    gsub(/\r/,"",$2)

    if (FNR>1)
        ref[$1]=$2

    next
}

FNR>1 {

    gsub(/\r/,"",$2)

    dut[$1]=$2

}

function verify(key,expected) {

    if (!(key in dut) || dut[key]!=expected) {

        print "FAIL:",key,"Expected:",expected,"Actual:",dut[key]

        errors++

    }

}

function require_ref(key) {

    if (!(key in ref)) {

        print "Missing reference field:",key

        errors++

    }

}

END {

    require_ref("Seed")
    require_ref("Expected_Retirements")
    require_ref("Expected_Field_Checks")
    require_ref("Branch_Taken")
    require_ref("Branch_Not_Taken")
    require_ref("Loads")
    require_ref("Stores")
    require_ref("Jumps")

    if (ref["Seed"]!=seed || ref["Expected_Retirements"]<=0 || ref["Expected_Field_Checks"]!=15*ref["Expected_Retirements"])
        errors++

    verify("Seed",seed)
    verify("Power_Mode",mode)

    verify("Expected_Retirements",ref["Expected_Retirements"])
    verify("Retirement_Packets",ref["Expected_Retirements"])
    verify("Matched_Packets",ref["Expected_Retirements"])
    verify("Mismatched_Packets",0)

    verify("Field_Checks",ref["Expected_Field_Checks"])
    verify("Field_Passed",ref["Expected_Field_Checks"])
    verify("Field_Failed",0)

    verify("Execution_Samples",ref["Expected_Retirements"])
    verify("Invalid_Samples",0)

    verify("Instruction_Kinds",37)
    verify("Instruction_Coverage",100)
    verify("Execution_Event_Coverage",100)

    verify("Branch_Taken",ref["Branch_Taken"])
    verify("Branch_Not_Taken",ref["Branch_Not_Taken"])
    verify("Loads",ref["Loads"])
    verify("Stores",ref["Stores"])
    verify("Jumps",ref["Jumps"])

    verify("Distribution_Checks",37)
    verify("Distribution_Passed",37)
    verify("Distribution_Failed",0)

    verify("Explicit_Checks",77)
    verify("Total_Checks",ref["Expected_Field_Checks"]+77)
    verify("Passed",ref["Expected_Field_Checks"]+77)
    verify("Failed",0)

    for (key in ref) {

        if (key ~ /^RAND_/) {

            verify(key,ref[key])

            instruction_types++

            instruction_total+=ref[key]

        }

    }

    if (instruction_types!=37)
        errors++

    if (instruction_total!=ref["Expected_Retirements"])
        errors++

    if (errors>0) {

        print "Seed",seed,"D" mode,": FAILED"

        exit 1

    }

    print "Seed",seed,"D" mode,": PASSED"

}

