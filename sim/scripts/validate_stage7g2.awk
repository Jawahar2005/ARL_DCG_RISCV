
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

function positive(key) {

    if (!(key in dut) || dut[key]<=0) {

        print "FAIL:",key,"must be positive"

        errors++

    }

}

END {

    if (ref["Seed"]!=seed || ref["Expected_Retirements"]<=0 || ref["Expected_Field_Checks"]!=15*ref["Expected_Retirements"])
        errors++

    verify("Seed",seed)
    verify("Power_Seed",pseed)
    verify("Power_Mode",mode)

    verify("Random_Operations",100)

    positive("RUN_Operations")
    positive("HALT_Operations")
    positive("BYPASS_Operations")

    verify("Expected_Retirements",ref["Expected_Retirements"])
    verify("Retirement_Packets",ref["Expected_Retirements"])
    verify("Matched_Packets",ref["Expected_Retirements"])
    verify("Mismatched_Packets",0)

    verify("Field_Checks",ref["Expected_Field_Checks"])
    verify("Field_Passed",ref["Expected_Field_Checks"])
    verify("Field_Failed",0)

    verify("Instruction_Kinds",37)
    verify("Instruction_Coverage",100)
    verify("Execution_Event_Coverage",100)
    verify("Invalid_Samples",0)

    verify("Branch_Taken",ref["Branch_Taken"])
    verify("Branch_Not_Taken",ref["Branch_Not_Taken"])
    verify("Loads",ref["Loads"])
    verify("Stores",ref["Stores"])
    verify("Jumps",ref["Jumps"])

    verify("Distribution_Passed",37)
    verify("Distribution_Failed",0)

    positive("Power_Samples")
    positive("Stable_Halt_Samples")
    positive("Stable_Bypass_Samples")
    positive("RUN_Samples")

    verify("Halt_Possible_Edges",4*dut["Stable_Halt_Samples"])

    verify("Halt_Possible_Edges",dut["Halt_Actual_Edges"]+dut["Halt_Suppressed_Edges"])

    if (mode==0)
        verify("Halt_Suppression",0)
    else
        verify("Halt_Suppression",100)

    verify("Bypass_Possible_Edges",4*dut["Stable_Bypass_Samples"])

    verify("Bypass_Actual_Edges",dut["Bypass_Possible_Edges"])

    verify("Bypass_Delivery",100)

    positive("Possible_Bank_Edges")
    positive("Possible_Bit_Edges")

    verify("Possible_Bank_Edges",dut["Actual_Bank_Edges"]+dut["Suppressed_Bank_Edges"])

    verify("Possible_Bit_Edges",dut["Actual_Bit_Edges"]+dut["Suppressed_Bit_Edges"])

    verify("Completed",1)
    verify("DUT_Fault",0)
    verify("Reference_Fault",0)

    verify("Instruction_Count",ref["Expected_Retirements"])

    verify("Base_Checks",77)
    verify("Explicit_Checks",97)

    positive("Protocol_Checks")

    verify("Protocol_Passed",dut["Protocol_Checks"])
    verify("Protocol_Failed",0)

    verify("Total_Checks",ref["Expected_Field_Checks"]+97+dut["Protocol_Checks"])

    verify("Passed",dut["Total_Checks"])
    verify("Failed",0)

    for (key in ref) {

        if (key ~ /^RAND_/) {

            verify(key,ref[key])

            kinds++

            instruction_total+=ref[key]

        }

    }

    if (kinds!=37)
        errors++

    if (instruction_total!=ref["Expected_Retirements"])
        errors++

    if (errors>0) {

        print "COMBINED STRESS VALIDATION FAILED"
        print "Validation errors:",errors

        exit 1

    }

    print "Seed",seed,"D" mode,"COMBINED STRESS PASSED"

}

